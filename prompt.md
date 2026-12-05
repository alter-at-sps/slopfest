I have a clone of the Monado OpenXR runtime here and im looking into making a driver for my own custom trackers "Astros".

So far the plan for the trackers is this:
 - the tracker contains an IMU, two float inputs (grip and trigger) and two bool inputs (A and X face buttons)
 - it has a tracking ring ideal for constilation tracking (led model TDB)
 - all tarckers communicate with the host over bluetooth le packets

can you read through the repo thoroughly, get familiar with all the parts and systems of the docs, conventions, and codebase and plan out how the driver should be architected to properly integrate with the rest of Monado? Try to reuse any parts of Monado that already exist before implementing them yourself.

do not write any code yet.

warn: do *not* write outside of the monado repo or install anything to the global system.
note: do not implement a full system, only implement a device driver whcih will plug into ther system builders.
