// Adapted from PawCursor, copyright (c) 2026 miniongk. See licenses/PawCursor-MIT.txt.
using System;

// Desktop-independent input. x and y are pixels relative to the virtual
// desktop. The motion integrator converts to the ground plane exactly once.
internal struct FrameInput
{
    public double time, dt, x, y, width, height, unit;
    public int press, scroll, volume;
    public bool grab, busy, reset, fastRest, toy;
    public string demo;
}

internal sealed partial class Kitten
{
    public readonly Pursuit path = new Pursuit();
    readonly Footwork feet = new Footwork();
    readonly ShakeDetector shakes = new ShakeDetector();
    readonly Random rng = new Random(Guid.NewGuid().GetHashCode());

    public Posture pose;
    public string state;
    public int hit;
    public bool voice, ball;
    public double x, y;

    Posture body, previous;
    V restAnchor, centerOfPlay, jumpFrom, jumpTo, jumpSlideVel;
    double rest, age, blend, stride, fast, slow, look, blink, pause, lookX, lookY;
    double busyAge, hold, heldTime, releaseTime, quietWheel, rollSpeed, rollPhase, step;
    double swatTime, tapDelay, calling = -1, queued, volume, stillTime;
    double earSpring, earVel, prevSpeed, peakCursorSpeed, gaitMix;
    double jumpDuration, jumpHeight, jumpYaw, pounceCooldown;
    double runApproachTime, idleQuirkCooldown, idleQuirkAt;
    double petCharge, petPhase, petLean, startleCooldown, sleepPeek, energy, pupilSmooth;
    double blinkTimer, nextBlink, blinkDur, earTwitchTimer, earTwitchNext;
    int paw, pending, wheelSign, blinkKind, earTwitchSide;
    string action, manual;
    double duration;
    bool initialized, standing, fastWake, pouncePreview, jumpLaunched, quickRest, petWasSitting;
    bool approachActive, approachWillPounce, idleQuirkTried, idleQuirkPlaying;

    public void Reset(V point, V pixels, double time)
    {
        path.Reset(point);
        restAnchor = point;
        shakes.Clear(pixels, time);
        feet.Reset();
        action = state = "idle";
        manual = "";
        rest = age = stride = fast = slow = look = blink = pause = lookX = lookY = 0;
        busyAge = hold = heldTime = releaseTime = quietWheel = rollSpeed = rollPhase = step = 0;
        swatTime = tapDelay = queued = volume = duration = stillTime = 0; calling = -1;
        earSpring = earVel = prevSpeed = peakCursorSpeed = gaitMix = 0;
        jumpFrom = jumpTo = point; jumpSlideVel = new V(); jumpDuration = .58; jumpHeight = 44; jumpYaw = path.yaw; pounceCooldown = 0;
        runApproachTime = 0; idleQuirkCooldown = 6; idleQuirkAt = 0;
        petCharge = petPhase = petLean = startleCooldown = sleepPeek = pupilSmooth = 0; energy = .85;
        blinkTimer = 0; nextBlink = 2.6; blinkDur = .18; blinkKind = 0;
        earTwitchTimer = 0; earTwitchNext = 3.8; earTwitchSide = 1;
        paw = pending = 0;
        blend = 1;
        standing = fastWake = pouncePreview = jumpLaunched = petWasSitting = approachActive = approachWillPounce = idleQuirkTried = idleQuirkPlaying = ball = voice = false;
        previous = pose = body = Moves.Idle(0);
        initialized = true;
    }

    void Change(string next, double seconds)
    {
        if (action == next) return;
        bool gaitShift = (action == "walk" && next == "run") || (action == "run" && next == "walk");
        if (gaitShift)
        {
            // Keep locomotion live through the continuous Walk->Trot->Gallop blendspace
            // instead of crossfading from a frozen snapshot!
            action = next;
            return;
        }
        previous = body;
        action = next; age = 0; blend = seconds;
        if (next == "walk" || next == "run")
        {
            stride = feet.AlignStride(next == "run", body);
            gaitMix = next == "run" ? 1 : 0;
        }
        if (next == "roll") rollPhase = rollSpeed = quietWheel = 0;
        if (next == "wake" || next == "roll" || next == "purr360" || next == "spinFall" || next == "pounce" || next == "earScratch" || next == "peekBug" || next == "startle")
            feet.Reset();
    }

    static int PawKey(string name)
    {
        return name == "pawLeft" ? 1 : name == "pawRight" ? 2 : name == "pawBoth" ? 3 : 0;
    }

    void StartPounce(V targetPoint, bool preview)
    {
        pouncePreview = preview;
        jumpLaunched = false;
        jumpFrom = path.center;
        // Carry a gentle fraction of current running velocity into the crouch brake
        V cv = path.ChaseVelocity;
        double cvLen = cv.Length;
        jumpSlideVel = preview || cvLen < 1 ? new V() : cv * (Math.Min(240, cvLen * .45) / cvLen);
        if (preview)
        {
            jumpYaw = path.yaw;
            jumpTo = path.center;
            jumpDuration = .66;
            jumpHeight = 44;
        }
        else
        {
            V delta = targetPoint - path.center;
            jumpYaw = Math.Atan2(delta.x, delta.z);
            V goal = targetPoint - Pursuit.Forward(jumpYaw) * Pursuit.Radius;
            V spanVec = goal - jumpFrom;
            double vis = Pursuit.Visible(spanVec);
            double maxSpan = 380;
            if (vis > maxSpan) goal = jumpFrom + spanVec * (maxSpan / vis);
            jumpTo = goal;
            double span = Pursuit.Visible(jumpTo - jumpFrom);
            jumpDuration = Ease.Bound(.54 + span * .00028, .56, .66);
            jumpHeight = Ease.Bound(38 + span * .036, 38, 52);
        }
        path.pivoting = false;
        Change("pounce", .08);
        age = 0;
    }

    void Demo(ref FrameInput f, V point)
    {
        string name = f.demo;
        if (string.IsNullOrEmpty(name)) return;
        manual = "";
        int hand = PawKey(name);
        if (hand != 0) { f.press = hand; return; }
        if (name == "meow") { f.volume = 1; return; }
        if (name == "roll") { f.scroll = 120; return; }
        if (name == "pounce")
        {
            manual = "pounce";
            duration = .66;
            StartPounce(point, true);
            return;
        }
        if (name == "purr360" || name == "spinFall")
        {
            centerOfPlay = point;
            Change(name, .12);
            age = 0;
            path.pivoting = false;
            return;
        }
        manual = name;
        duration = name == "wake" ? 2.8 : name == "wash" ? 2.45 : name == "knead" ? 2.65 :
            name == "earScratch" ? 2.35 : name == "peekBug" ? 2.75 : name == "startle" ? .58 :
            name == "lieDown" ? 2.1 : name == "sleep" ? 4.3 : name == "stretch" ? 2.4 : 3;
        fastWake = false;
        Change(name == "stretch" ? "idle" : name, name == "sit" ? .34 : .18);
        age = 0;
    }

    void TrackGait(double dt)
    {
        bool run = action == "run", walking = action == "walk";
        double speed = path.curb;
        double targetMix = Ease.Ramp(speed, 255, 435);
        // Smooth, unhurried gear-shift (~0.35s) between Walk -> Trot/Canter -> Gallop
        gaitMix = Ease.Mix(gaitMix, targetMix, Ease.Follow(targetMix > gaitMix ? 5.4 : 4.6, dt));
        slow = speed < 9 ? slow + dt : 0;
        if (gaitMix > .38) Change("run", 0);
        else if ((run && gaitMix < .22) || (!run && !walking && speed > 18) || path.pivoting) Change("walk", .16);
        else if (!run && (!walking || slow > .06)) Change("idle", .20);
    }
    Posture Gait(double dt, bool run)
    {
        bool demo = manual == "walk" || manual == "run";
        double g = demo ? (run ? 1 : 0) : gaitMix;
        double length = Ease.Mix(40, 100, g);
        double target = length * Ease.Mix(2.4, 2.9, g);
        double stretch = demo ? 1 : Ease.Bound(path.speed / target, 1, Ease.Mix(1.22, 1.32, g) + .42 * Math.Pow(Math.Sin(path.yaw), 4));
        double v = path.travel.Dot(Pursuit.Forward(path.yaw));
        double rate = demo ? target / length : v / (length * stretch);
        double minRate = Ease.Mix(-3.5, 1.6, Ease.Ramp(g, .35, .85));
        double maxRate = Ease.Mix(3.6, 4.6, g);
        rate = Ease.Bound(rate, minRate, maxRate);
        stride = Ease.Fraction(stride + dt * rate);
        return Moves.Locomotion(g, stride, length * stretch);
    }

    void Tap(int button, double dt)
    {
        hit = 0;
        tapDelay += dt;
        if (button != 0)
        {
            if (paw == 0 || swatTime > .68)
            {
                paw = button; pending = 0; swatTime = 0;
            }
            else if (swatTime < .14 && (button | paw) == 3)
                paw = 3;
            else pending = button;
            tapDelay = 0;
        }
        if (paw == 0) return;
        double old = swatTime;
        swatTime += dt / (paw == 3 ? .52 : .42) * (swatTime >= .4 ? 1.25 : 1) * (pending != 0 ? 1.7 : 1);
        if (old < .4 && swatTime >= .4) hit = paw;
        if (swatTime >= 1 || pending != 0 && swatTime > .72)
        {
            paw = pending; pending = 0; swatTime = 0;
        }
    }

    void Strike(ref Posture p, V point, double weight)
    {
        Moves.Swat(ref p, paw, swatTime, path.yaw, weight);
        V forward = Pursuit.Forward(path.yaw + p.yaw);
        V side = Pursuit.Right(path.yaw + p.yaw);
        V offset = point - path.center - forward * 40 - side * (paw == 3 ? 0 : paw == 1 ? 5 : -5);
        offset *= Math.Min(1, 26 / Math.Max(.1, offset.Length)) * Ease.Window(swatTime, .16, .40, .55, .83);
        V correction = new V(offset.Dot(side), 0, offset.Dot(forward));
        if (paw != 2) p.fl += correction;
        if (paw != 1) p.fr += correction;
    }


    void Aim(ref Posture p, double dt, double weight)
    {
        V aim = path.cursor + path.velocity * .12 - path.center;
        double yaw = Ease.Delta(Math.Atan2(aim.x, aim.z) - path.yaw);
        double gaze = Ease.Bound(yaw, -.85, .85);
        double attention = Ease.Follow(18, dt);
        look = Ease.Mix(look, gaze, attention);
        lookX = Ease.Mix(lookX, Ease.Bound((yaw - look) * 2.4 + .33 * look, -1, 1), attention);
        lookY = Ease.Mix(lookY, Ease.Bound((aim.Length - 42) * .013, -.6, .6), attention);
        p.look.x += look * weight;
        p.gazeX += lookX * weight; p.gazeY += lookY * weight;
    }
    void OverlayVoice(int key, double dt)
    {
        voice = false;
        if (key != 0) queued = key;
        if (queued != 0 && action != "spinFall" && action != "purr360" && action != "roll" && action != "wake")
        {
            volume = queued == -2 ? .2 : queued < 0 ? .57 : 1;
            calling = 0; voice = true; queued = 0;
            if (Math.Cos(path.yaw) < .15 && path.screenSpeed < 30)
                path.Pivot(path.yaw >= 0 ? .78 : -.78, 330 / Pursuit.Radius);
        }
        if (calling >= 0)
        {
            calling += dt;
            if (calling > 1.1) calling = -1;
        }
    }
    static V Plane(V raw, double unit)
    {
        return new V(raw.x / unit, 0, raw.z / (unit * Axes.Below));
    }

    void Direct(ref FrameInput f, V pixels, V point, double dt)
    {
        double unit = f.unit > 0 ? f.unit : 1;
        double curCatX = path.center.x * unit;
        double curCatY = path.center.z * unit * Axes.Below;
        double hoverX = (pixels.x - curCatX) / unit;
        double hoverY = (pixels.z - (curCatY - 24 * unit)) / unit;
        double hoverDist = Math.Sqrt(hoverX * hoverX + hoverY * hoverY);
        // Generous elliptical body/head petting zone (head, ears & back) with exit hysteresis
        bool inPetZone = (hoverX * hoverX) / (46.0 * 46.0) + (hoverY * hoverY) / (40.0 * 40.0) <= 1.0;
        bool inPetExit = (hoverX * hoverX) / (60.0 * 60.0) + (hoverY * hoverY) / (52.0 * 52.0) <= 1.0;
        double visibleGap = Pursuit.Visible(point - path.center);
        double restMove = Pursuit.Visible(point - restAnchor);

        bool eventNow = f.grab || f.press != 0 || f.scroll != 0 || f.volume != 0;
        bool restingSleep = action == "sleep" || action == "lieDown";
        // Close-range personal deadzone: when cursor moves smoothly into/around the kitten's
        // immediate space (e.g. reaching over to pet its head), hold the body still and track
        // with eyes/head instead of dodging or backing away, while still letting a walking cat
        // finish approaching a distant stopped cursor!
        bool inDeadzone = !f.fastRest && !eventNow && !idleQuirkPlaying && (
            (inPetZone && path.screenSpeed < 560) ||
            ((action == "idle" || action == "sit") && visibleGap < path.RestRadius + 28 && path.screenSpeed < 480) ||
            (action == "walk" && visibleGap <= path.RestRadius + 2 && path.screenSpeed < 480));
        bool sitWatch = !f.fastRest && action == "sit" && !eventNow && !idleQuirkPlaying && visibleGap < 108;
        bool moved = f.fastRest ? restMove > 2.5 : (restingSleep ? (!inPetZone && restMove > 34) : (!sitWatch && !inDeadzone && restMove > 2.5));
        // Tiny accidental mouse nudge while sleeping triggers a lazy ear-twitch & eye-slit peek without yanking awake!
        if (!f.fastRest && restingSleep && !eventNow && restMove > 2.5 && restMove <= 34 && path.screenSpeed > 12)
            sleepPeek = 1;
        sleepPeek = Math.Max(0, sleepPeek - dt * 1.15);
        startleCooldown = Math.Max(0, startleCooldown - dt);

        if (moved || eventNow)
        {
            restAnchor = point;
            if (action != "roll") path.pivoting = false;
            if (action != "pounce" && action != "startle") manual = "";
            if (idleQuirkPlaying)
            {
                idleQuirkPlaying = false;
                Change("idle", .15);
            }
            if (restingSleep && f.scroll == 0)
            {
                fastWake = true;
                shakes.Clear(pixels, f.time);
                Change("wake", .3);
            }
        }
        pounceCooldown = Math.Max(0, pounceCooldown - dt);
        idleQuirkCooldown = Math.Max(0, idleQuirkCooldown - dt);
        peakCursorSpeed = Math.Max(path.screenSpeed, peakCursorSpeed * Math.Exp(-dt * 4.5));
        busyAge = f.busy ? busyAge + dt : 0;
        Demo(ref f, point);
        if (manual != "" && age >= duration)
        {
            manual = "";
            if (idleQuirkPlaying)
            {
                idleQuirkPlaying = false;
                Change("sit", .24);
            }
        }
        bool pouncing = action == "pounce";
        bool startling = action == "startle";
        bool playing = action == "spinFall" || action == "purr360";
        // Gentle petting / head-scritch detector: stroking slowly over the kitten's head/back
        // melts it into a blissful purr; deadzone keeps the kitten still while your cursor approaches!
        bool canPet = !f.toy && !f.fastRest && !playing && !pouncing && !startling && !f.grab && f.press == 0 && f.scroll == 0 &&
            action != "roll" && action != "wake" && shakes.Count < 2 && (manual == "" || idleQuirkPlaying);
        bool stroking = canPet && (action == "pet" ? inPetExit : inPetZone) && path.screenSpeed >= 12 && path.screenSpeed <= (action == "pet" ? 560 : 480);
        if (stroking)
        {
            petCharge = Math.Min(1.5, petCharge + dt * 3.4);
            double sideLocal = (point - path.center).Dot(Pursuit.Right(path.yaw)) / 22.0;
            petLean = Ease.Mix(petLean, Ease.Bound(sideLocal, -1, 1), Ease.Follow(8, dt));
        }
        else
        {
            double decay = action == "pet" && canPet && inPetExit ? .75 : 2.8;
            petCharge = Math.Max(0, petCharge - dt * decay);
        }
        if (action != "pet" && petCharge >= .65 && canPet)
        {
            petWasSitting = action == "sit" || action == "lieDown" || action == "sleep";
            idleQuirkPlaying = false;
            manual = "";
            petPhase = 0;
            path.pivoting = false;
            Change("pet", .20);
        }
        if (action == "pet")
        {
            petPhase += dt;
            if (petCharge <= .10 || !canPet)
                Change(petWasSitting ? "sit" : "idle", .26);
        }
        bool petting = action == "pet";
        // Rare authentic startled mini-hop when cursor darts straight onto a resting kitten at extreme speed
        if (!f.toy && !f.fastRest && !playing && !pouncing && !petting && !startling && startleCooldown <= 0 && !eventNow &&
            (action == "idle" || action == "sit" || action == "lieDown" || (action == "walk" && age < .20)) &&
            hoverDist < 32 && path.screenSpeed > 1850 && manual == "" && shakes.Count < 2)
        {
            startleCooldown = 12.0;
            petCharge = 0;
            path.pivoting = false;
            Change("startle", .05);
            age = 0;
            startling = true;
        }
        if (startling && age >= .58)
        {
            Change("idle", .18);
            startling = false;
        }
        if (f.toy || playing || pouncing || petting || stroking || startling || f.scroll != 0 || f.grab || manual != "") shakes.Clear(pixels, f.time, .16);
        int shake = shakes.Push(pixels, f.time);
        if (shake > 0 && !playing && !pouncing && !petting && !startling)
        {
            Change(shake == 2 ? "spinFall" : "purr360", .14);
            centerOfPlay = Plane(shakes.Middle, f.unit);
            path.pivoting = false;
            playing = true;
        }
        if (action == "spinFall" && age >= 3.6 || action == "purr360" &&
            (age >= 2.6 || Pursuit.Visible(point - centerOfPlay) > 175 || f.press != 0 || f.grab))
        {
            Change("idle", .18);
            playing = false;
            releaseTime = .25;
        }
        if (pouncing)
        {
            double u = Ease.Limit(age / Math.Max(.1, jumpDuration));
            if (!pouncePreview)
            {
                if (u < .26)
                {
                    // Gentle braking slide into hunter crouch (no sudden dead freeze!)
                    double slideDecay = 1 - u / .26;
                    path.center += jumpSlideVel * (slideDecay * dt);
                    V delta = point - path.center;
                    if (delta.Squared > 4) jumpYaw = Math.Atan2(delta.x, delta.z);
                }
                else if (u <= .78)
                {
                    if (!jumpLaunched)
                    {
                        jumpLaunched = true;
                        jumpFrom = path.center;
                        V delta = point - jumpFrom;
                        if (delta.Squared > 4) jumpYaw = Math.Atan2(delta.x, delta.z);
                        V goal = point - Pursuit.Forward(jumpYaw) * Pursuit.Radius;
                        V spanVec = goal - jumpFrom;
                        double vis = Pursuit.Visible(spanVec);
                        if (vis > 380) goal = jumpFrom + spanVec * (380 / vis);
                        jumpTo = goal;
                    }
                    else if (u < .52)
                    {
                        // Subtle aim correction only in early ascent; stay ballistic afterward
                        V delta = point - jumpFrom;
                        double liveYaw = delta.Squared > 4 ? Math.Atan2(delta.x, delta.z) : jumpYaw;
                        V liveGoal = point - Pursuit.Forward(liveYaw) * Pursuit.Radius;
                        V spanVec = liveGoal - jumpFrom;
                        double vis = Pursuit.Visible(spanVec);
                        if (vis > 380) liveGoal = jumpFrom + spanVec * (380 / vis);
                        jumpTo = V.Mix(jumpTo, liveGoal, Ease.Follow(2.2, dt));
                        V dir = jumpTo - jumpFrom;
                        if (dir.Squared > 4) jumpYaw = Math.Atan2(dir.x, dir.z);
                    }
                    double s = Ease.Limit((u - .26) / .52);
                    // True ballistic horizontal curve: energetic launch, natural gentle deceleration
                    double flight = 1 - Math.Pow(1 - s, 1.32);
                    path.center = V.Mix(jumpFrom, jumpTo, flight);
                }
                else
                {
                    // Soft forward landing carry-through (no brick-wall dead stop)
                    V remVec = point - Pursuit.Forward(jumpYaw) * Pursuit.Radius - path.center;
                    double remVis = Pursuit.Visible(remVec);
                    if (remVis > 8)
                    {
                        double decay = 1 - Ease.Limit((u - .78) / .22);
                        double carry = Math.Min(remVis / Math.Max(.02, dt), 190 * decay);
                        path.center += remVec * (carry * dt / Math.Max(.001, remVec.Length));
                    }
                }
                path.yaw += Ease.Delta(jumpYaw - path.yaw) * Ease.Follow(20, dt);
            }
            if (age >= jumpDuration)
            {
                bool keepRunning = false;
                if (!pouncePreview)
                {
                    double rem = Pursuit.Visible(point - path.center);
                    keepRunning = rem > 80;
                    V exitVel = Pursuit.Forward(jumpYaw) * (keepRunning ? Math.Min(680, rem * 2.2) : 35);
                    path.LandAt(path.center, jumpYaw, exitVel);
                }
                pouncePreview = false;
                jumpLaunched = false;
                pounceCooldown = 3.5 + rng.NextDouble() * 2.0;
                peakCursorSpeed = 0;
                approachActive = false;
                runApproachTime = 0;
                manual = "";
                if (keepRunning)
                {
                    gaitMix = .85;
                    Change("run", .10);
                }
                else
                {
                    gaitMix = 0;
                    Change("idle", .12);
                }
                pouncing = false;
            }
        }
        if (f.scroll != 0 && !playing && !pouncing && !petting && !startling)
        {
            Change("roll", .117);
            quietWheel = 0;
            wheelSign = f.scroll > 0 ? 1 : -1;
            if (path.screenSpeed < 35) path.Pivot(-wheelSign * 1.135, 260 / Pursuit.Radius);
        }
        if (action == "roll")
        {
            quietWheel += dt;
            double speed = quietWheel > .16 ? 3.3 : 1.18 + Ease.Ramp(Math.Abs(f.scroll), 120, 480) * 2;
            rollSpeed = Ease.Mix(rollSpeed, speed, Ease.Follow(14, dt));
            double next = rollPhase + rollSpeed * dt;
            if (quietWheel > .16 && Math.Floor(next + .1) > Math.Floor(rollPhase + .1))
            {
                Change("idle", .255); pause = .255;
            }
            rollPhase = next;
        }
        if (f.toy && (playing || pouncing || petting || startling || action == "roll"))
        {
            manual = ""; Change("idle", .08);
            playing = pouncing = petting = startling = false;
        }
        OverlayVoice(f.volume, dt);
        bool willHold = (f.grab || manual == "stretch") && !playing && !pouncing && !petting && !startling;
        if (playing || pouncing || petting || startling || willHold || action == "roll")
        {
            paw = pending = hit = 0;
            if (playing) calling = -1;
        }
        else Tap(f.press, dt);
        heldTime = willHold ? heldTime + dt : 0;
        hold = Ease.Bound(hold + (willHold ? dt / .24 : -dt / .2), 0, 1);
        ball = willHold;
        if (moved || eventNow || (manual != "" && !idleQuirkPlaying) || calling >= 0 || playing || pouncing || petting || startling ||
            action == "roll" || action == "wake" || ball || f.demo != null && f.demo != "")
        {
            if (moved || eventNow || playing || pouncing || petting || startling || action == "roll" || action == "wake" || ball)
            {
                rest = 0; standing = false; idleQuirkTried = false; idleQuirkAt = 0;
            }
            else if (!idleQuirkPlaying)
            {
                rest = 0; standing = false;
            }
        }
        else if (!idleQuirkPlaying && paw == 0 && !(inDeadzone && path.screenSpeed > 15)) rest += dt;
        // Subtle natural energy rhythm: sprinting/pouncing tires slightly; resting/petting recovers
        if (action == "run") energy = Math.Max(.25, energy - dt * .055);
        else if (pouncing) energy = Math.Max(.25, energy - dt * .22);
        else if (action == "sleep" || action == "lieDown" || action == "sit" || petting) energy = Math.Min(1, energy + dt * .085);
        else energy = Math.Min(1, energy + dt * .02);
        if (rest > .5 && !standing && !path.pivoting)
        {
            standing = true;
            double goal = path.RestDirection(0, f.width / f.unit, 0, f.height / f.unit / Axes.Below);
            if (Math.Abs(Ease.Delta(path.yaw - goal)) > .04) path.Pivot(goal, 95 / Pursuit.Radius);
        }
        if (action == "spinFall")
        {
            double target = -Math.PI / 4;
            if (age > .37 && age < 1.48)
                path.yaw += Ease.Delta(target - path.yaw) * Math.Min(1, dt / Math.Max(dt, 1.44 - age));
        }
        // Tier 3 (Run-up + optional Pounce): When the cursor is very far away, first sprint
        // to close into striking range, then probabilistically (energy-influenced ~35-65%)
        // pause-crouch and pounce right onto the cursor.
        if (!f.toy && !f.fastRest && !playing && !pouncing && !petting && !startling && !willHold && action != "roll" && action != "sleep" && action != "wake" &&
            manual == "" && shakes.Count < 2)
        {
            if (visibleGap > 145 && !approachActive && action != "run")
                path.RestRadius = 35 + rng.NextDouble() * 19;
            if (visibleGap > 440 && !approachActive && pounceCooldown <= 0)
            {
                approachActive = true;
                runApproachTime = 0;
                approachWillPounce = rng.NextDouble() < (.35 + .30 * energy);
            }
            if (approachActive)
            {
                if (visibleGap < 165)
                {
                    approachActive = false;
                    runApproachTime = 0;
                }
                else
                {
                    if (action == "run" || path.curb > 180) runApproachTime += dt;
                    // After a genuine running approach (0.22s+), once in sweet-spot leap range
                    // (205..405 units), plant paws, crouch briefly, and leap right onto the cursor!
                    if (approachWillPounce && pounceCooldown <= 0 && runApproachTime >= .22 &&
                        visibleGap >= 205 && visibleGap <= 405)
                    {
                        approachActive = false;
                        runApproachTime = 0;
                        StartPounce(point, false);
                        pouncing = true;
                    }
                }
            }
        }
        else
        {
            approachActive = false;
            runApproachTime = 0;
        }
        if (f.fastRest) path.RestRadius = Pursuit.Radius;
        V pursuer = point;
        if (willHold) pursuer += new V(0, 0, 7.5 / Axes.Below);
        bool brake = shakes.Count >= 2 || action == "purr360";
        if (action == "purr360") pursuer = centerOfPlay;
        else if (brake) pursuer = Plane(shakes.Middle, f.unit);
        releaseTime = Math.Max(0, releaseTime - dt);
        bool holdStill = action == "spinFall" || pouncing || petting || startling || sitWatch || inDeadzone || (!f.fastRest && petCharge > .08);
        path.Follow(pursuer, brake ? new V() : path.velocity, dt, holdStill, brake, releaseTime > 0);
        if (playing || pouncing || petting || startling || action == "roll" || manual != "" && manual != "stretch") return;
        if (action == "wake" && age < (fastWake ? .29 : 2.8) && manual == "" && !eventNow) return;
        quickRest = f.fastRest;
        double sitAt = quickRest ? 1.0 : 2.5;
        double lieAt = quickRest ? 2.2 : 9.0;
        double sleepAt = quickRest ? 3.71 : 12.5;
        // Spontaneous pre-sleep feline quirks (wash, knead, gentle curiosity tap, or rare easter eggs)
        // Only occasionally (global 20-30s cooldown, at most once per rest), keeping desktop life fresh!
        if (!quickRest && action == "sit" && !idleQuirkTried && !path.pivoting && idleQuirkCooldown <= 0 &&
            paw == 0 && calling < 0 && busyAge <= 0 && !willHold)
        {
            if (idleQuirkAt <= 0) idleQuirkAt = 4.2 + rng.NextDouble() * 2.6;
            if (rest >= idleQuirkAt)
            {
                idleQuirkTried = true;
                if (rng.NextDouble() < .65)
                {
                    idleQuirkCooldown = 20 + rng.NextDouble() * 10;
                    double roll = rng.NextDouble();
                    double washCut = energy < .50 ? .36 : .24;
                    if (roll < washCut)
                    {
                        manual = "wash"; duration = 2.45; idleQuirkPlaying = true;
                        Change("wash", .20); age = 0;
                        return;
                    }
                    else if (roll < .44)
                    {
                        manual = "knead"; duration = 2.65; idleQuirkPlaying = true;
                        Change("knead", .20); age = 0;
                        return;
                    }
                    else if (roll < .64)
                    {
                        // Playful curiosity poke at the idle cursor (left or right paw)
                        Tap(rng.Next(2) == 0 ? 1 : 2, dt);
                    }
                    else if (roll < .82)
                    {
                        // Easter egg 1: authentic hind-leg ear scratch + head shake!
                        manual = "earScratch"; duration = 2.35; idleQuirkPlaying = true;
                        Change("earScratch", .18); age = 0;
                        return;
                    }
                    else
                    {
                        // Easter egg 2: spot & bat at an invisible floating butterfly!
                        manual = "peekBug"; duration = 2.75; idleQuirkPlaying = true;
                        Change("peekBug", .18); age = 0;
                        return;
                    }
                }
            }
        }
        if (busyAge > .22 && path.screenSpeed < 25) Change("loading", .31);
        else if (rest > lieAt && !path.pivoting)
        {
            if (action == "lieDown" && age >= 1.51 && rest >= sleepAt) Change("sleep", .22);
            else if (action != "sleep") Change("lieDown", .18);
        }
        else if (rest >= sitAt && !path.pivoting) Change("sit", .34);
        else if (pause > 0) pause -= dt;
        else TrackGait(dt);
    }

    Posture BasePose(double dt)
    {
        switch (action)
        {
            case "walk": return Gait(dt, false);
            case "run": return Gait(dt, true);
            case "sit": return Moves.Sit(age, false);
            case "loading":
                if (manual == "loading" || rest >= 1) return Moves.Sit(age, true);
                Posture lp = Moves.Idle(age);
                lp.spinner = 1;
                return lp;
            case "lieDown":
                {
                    double u = Ease.Limit((manual == "lieDown" ? 0 : .2775) + age / 2.1);
                    Posture p = Moves.Settle(u);
                    if (u >= 1)
                    {
                        // Gentle cozy breathing while lying awake before falling asleep
                        double breath = Math.Sin(age * 2.2);
                        p.chest.y += .45 * breath;
                        p.head.y += .25 * breath;
                    }
                    if (manual != "lieDown")
                    {
                        double sleepAt = quickRest ? 3.71 : 12.5;
                        p.snooze = quickRest ? Ease.Ramp(u, .91, .99) : Ease.Ramp(rest, sleepAt - 1.0, sleepAt - .1);
                    }
                    return p;
                }
            case "sleep": return Moves.Sleep(age);
            case "wake":
                return Moves.Wake(Ease.Limit(fastWake ? age / .88 : age / 2.8));
            case "roll": return Moves.Roll(rollPhase);
            case "purr360": return Moves.Purr(Ease.Limit(age / 2.6));
            case "spinFall": return Moves.Stumble(Ease.Limit(age / 3.6));
            case "wash": return Moves.Wash(Ease.Limit(age / 2.45));
            case "knead": return Moves.Knead(Ease.Limit(age / 2.65));
            case "pounce": return Moves.Pounce(Ease.Limit(age / Math.Max(.1, jumpDuration)), jumpHeight);
            case "earScratch": return Moves.EarScratch(Ease.Limit(age / 2.35));
            case "peekBug": return Moves.PeekBug(Ease.Limit(age / 2.75));
            case "pet": return Moves.Pet(petPhase, petLean, petWasSitting);
            case "startle": return Moves.Startle(Ease.Limit(age / .58));
            default: return Moves.Idle(age);
        }
    }

    void Enliven(ref Posture p, double dt)
    {
        bool busy = action == "spinFall" || action == "roll" || action == "sleep" || action == "wake";
        // Second-order ear spring driven by acceleration, turns and paw impacts.
        double accel = (path.speed - prevSpeed) / Math.Max(.008, dt);
        prevSpeed = path.speed;
        double impulse = Ease.Bound(accel * .00045, -.28, .28) + (hit != 0 ? .26 : 0);
        int steps = Math.Max(1, (int)Math.Ceiling(dt / .012));
        double h = dt / steps;
        for (int i = 0; i < steps; i++)
        {
            earVel += ((-earSpring) * 260 - earVel * 16 + impulse * 42) * h;
            earSpring = Ease.Bound(earSpring + earVel * h, -.35, .35);
            impulse = 0;
        }
        // Organic irregular blinking + affectionate slow-blink ("cat I-love-you") when calm
        if (quickRest)
        {
            blink += dt;
            if (blink > 4.4) blink -= 4.4;
            if (!busy && p.open > .6 && p.happy < .3 && p.dizzy < .1)
            {
                double dip = Ease.Window(blink, 3.82, 3.90, 3.95, 4.06);
                p.open = Math.Min(p.open, 1 - .95 * dip);
            }
        }
        else
        {
            blinkTimer += dt;
            if (blinkTimer >= nextBlink + blinkDur)
            {
                blinkTimer = 0;
                nextBlink = 2.1 + rng.NextDouble() * 4.3;
                double r = rng.NextDouble();
                if ((action == "idle" || action == "sit") && r < .14)
                {
                    blinkKind = 2; blinkDur = .72; // Affectionate slow-blink
                }
                else if (r < .28)
                {
                    blinkKind = 1; blinkDur = .36; // Playful double-blink
                }
                else
                {
                    blinkKind = 0; blinkDur = .18; // Normal blink
                }
            }
            if (!busy && action != "pet" && action != "startle" && p.open > .6 && p.happy < .3 && p.dizzy < .1 && blinkTimer >= nextBlink)
            {
                double bu = Ease.Limit((blinkTimer - nextBlink) / Math.Max(.08, blinkDur));
                double dip = blinkKind == 1
                    ? Math.Max(Ease.Pulse(bu, .24, .20), Ease.Pulse(bu, .76, .20))
                    : blinkKind == 2
                        ? Ease.Window(bu, 0, .35, .62, 1)
                        : Ease.Pulse(bu, .45, .45);
                p.open = Math.Min(p.open, 1 - .95 * dip);
                if (blinkKind == 2) p.happy = Math.Max(p.happy, .38 * dip);
            }
        }
        // Independent organic ear flicks (listening to ambient sounds)
        earTwitchTimer += dt;
        double twitchL = 0, twitchR = 0;
        if (earTwitchTimer >= earTwitchNext + .26)
        {
            earTwitchTimer = 0;
            earTwitchNext = quickRest ? 4.5 : (3.2 + rng.NextDouble() * 5.5);
            earTwitchSide = quickRest ? 1 : (rng.Next(2) == 0 ? 1 : -1);
        }
        if (earTwitchTimer >= earTwitchNext)
        {
            double tu = Ease.Limit((earTwitchTimer - earTwitchNext) / .26);
            double flick = Ease.Pulse(tu, .42, .42);
            if (earTwitchSide > 0) twitchL = flick; else twitchR = flick;
        }
        // Dynamic hunter pupil dilation: expands into glossy boba orbs when pouncing/swatting/hunting,
        // subtly relaxes into vertical almond when peacefully sitting or drowsy.
        double pace = Ease.Ramp(path.screenSpeed, 15, 240);
        double excited = Ease.Limit(pace * .45 + (paw != 0 ? .85 : 0) + (calling >= 0 ? .7 : 0) + (hold > 0 ? .75 : 0) +
            (action == "purr360" ? .95 : 0) + (action == "knead" ? .78 : 0) + (action == "wash" ? .62 : 0) +
            (action == "pounce" ? 1 : 0) + (action == "peekBug" ? .95 : 0) + (action == "startle" ? 1 : 0));
        double wantPupil = (action == "pounce" || action == "startle" || action == "peekBug" || paw != 0) ? .95
            : (action == "run" || hold > 0) ? .65
            : (action == "sit" && rest > 3.5 || action == "lieDown") ? -.35
            : (pace * .55 - .12);
        pupilSmooth = Ease.Mix(pupilSmooth, wantPupil, Ease.Follow(wantPupil > pupilSmooth ? 11 : 4.2, dt));
        if (p.pupil == 0) p.pupil = pupilSmooth;
        else p.pupil = Math.Max(p.pupil, pupilSmooth);

        if (!busy && action != "pet")
        {
            double sway = Math.Sin(step * 2.1);
            double turnEar = Ease.Bound(path.turnRate * .022, -.12, .12);
            p.earL += .04 * Math.Sin(step * 3.4) + .14 * twitchL + earSpring + turnEar;
            p.earR += .04 * Math.Sin(step * 3.4 + .9) + .14 * twitchR + earSpring - turnEar;
            p.spreadL += .09 * twitchL + .05 * excited + Math.Abs(earSpring) * .45;
            p.spreadR += .09 * twitchR + .05 * excited + Math.Abs(earSpring) * .45;
            if (action == "idle" || action == "sit")
            {
                double tilt = Ease.Bound(look * .28, -.20, .20) + .05 * sway;
                p.look.z += tilt;
            }
            p.tiltTip += .26 * Math.Sin(step * 3.1) + .35 * excited * Math.Sin(step * 5.8);
            p.spark = Ease.Limit(p.spark + excited * .85 + .25 * Ease.Ramp(path.speed, 12, 180));
            p.smile = Ease.Limit(p.smile + .45 + .45 * excited + (action == "sit" ? .28 : 0));
            p.blush = Ease.Limit(p.blush + .20 + .62 * excited + (p.happy > .4 ? .35 : 0));
        }
        else if (action == "sleep")
        {
            p.blush = Math.Max(p.blush, .34);
            p.smile = Math.Max(p.smile, .38);
            if (sleepPeek > .02)
            {
                double pk = Math.Sin(Math.PI * sleepPeek);
                p.open = Math.Max(p.open, .28 * pk);
                p.earL += .22 * pk;
                p.spreadL += .18 * pk;
            }
        }
    }

    public void Step(FrameInput f)
    {
        double dt = Ease.Bound(f.dt, .001, .06);
        double unit = f.unit > 0 ? f.unit : 1;
        V pixels = new V(f.x, 0, f.y);
        V point = Plane(pixels, unit);
        if (!initialized || f.reset)
        {
            Reset(point, pixels, f.time);
            dt = .016;
        }
        step += dt;
        path.Observe(point, f.time);
        Direct(ref f, pixels, point, dt);
        age += dt;
        if (path.screenSpeed < 12) stillTime += dt; else stillTime = 0;

        Posture target = BasePose(dt);
        double t = blend > 0 ? Ease.Smooth(age / blend) : 1;
        body = t < 1 ? Posture.Mix(previous, target, t) : target;

        Posture p = body;
        if (action == "wake") p.snooze *= Ease.Ramp(age, .10, 0);
        bool clipped = action == "roll" || action == "purr360" || action == "spinFall" || action == "pounce" ||
            action == "sleep" || action == "lieDown" || action == "wake" || action == "wash" || action == "knead" ||
            action == "earScratch" || action == "peekBug" || action == "pet" || action == "startle";
        double swayWeight = clipped ? 0 : (action == "sit" || action == "loading") ? .18 : 1;
        path.Sway(ref p, dt, swayWeight);

        double aimWeight = clipped || action == "loading" ? 0 : action == "sit" ? .85 : 1;
        if (paw != 0) aimWeight = Math.Max(aimWeight, 1);
        Aim(ref p, dt, aimWeight);

        if (paw != 0)
            Strike(ref p, point, Ease.Ramp(path.speed, 25, 160));
        if (calling >= 0)
            Moves.Call(ref p, calling, volume);
        if (hold > 0)
            Moves.Carry(ref p, heldTime, Ease.Smooth(hold));

        Enliven(ref p, dt);

        bool stationary = action == "idle" || action == "sit" || action == "loading" || action == "pet";
        bool lifted = action == "roll" || action == "purr360" || action == "spinFall" || action == "pounce" ||
            action == "sleep" || action == "lieDown" || action == "wake" || action == "wash" ||
            action == "earScratch" || action == "peekBug" || action == "startle";
        feet.Plant(ref p, path, dt, paw, stationary, lifted, hold);

        p.yaw += path.yaw;
        pose = p;

        if (action == "spinFall" || action == "purr360" || action == "roll" || action == "pounce" || action == "pet" || action == "startle") state = action;
        else if (ball) state = "stretch";
        else if (paw != 0) state = paw == 1 ? "pawLeft" : paw == 2 ? "pawRight" : "pawBoth";
        else if (calling >= 0) state = "meow";
        else state = action;

        x = path.center.x * unit;
        y = path.center.z * unit * Axes.Below;
    }
}

