// Moon maths. Plain C, so the tests can run it off the phone.

// Where the moon is in its cycle: 0 new, 0.25 first quarter, 0.5 full, 0.75 last quarter.
double MPPhase(double unixTime);
// The photo for that point: an odd number from 1 to 231.
int MPFrame(double phase);
// How much of the disc is lit, 0 to 1.
double MPLit(double phase);
// Outline of the lit part of a disc of radius 1 around (0,0), y down, northern
// hemisphere. Fills 2 * steps points.
void MPOutline(double phase, int steps, double *x, double *y);
// Diameter on the lock screen for a size slider value (0 to 100).
double MPDiameter(double slider, double screenWidth);
// The slider value that gives a diameter.
double MPSlider(double diameter, double screenWidth);
// The next time after unixTime that the phase reaches target (0 new, 0.5 full).
double MPNextPhase(double unixTime, double target);
// Earth to Moon, in kilometres.
double MPDistance(double unixTime);
// "Waxing Crescent" and so on.
const char *MPPhaseName(double phase);
// The name of the full moon at fullTime, such as "Super Blue Moon". Months are
// read in the phone's time zone.
void MPFullName(double fullTime, char *out, int size);
// The first moonrise after unixTime at that place (degrees, east and north are
// positive), or 0 if there is none in the next two days.
double MPNextRise(double unixTime, double lat, double lon);
// The city of a time zone. Returns 0 if the zone isn't known.
int MPZonePlace(const char *zone, double *lat, double *lon);
// Whether the new or full moon at "when" is an eclipse somewhere on Earth.
// Lunar: 1 total, 2 partial, 3 penumbral. Solar: 1. Otherwise 0.
int MPEclipse(double when, int full);
// What is special about today: an MPEffects kind, or -1. A full moon's night runs
// from 6 am to 6 am; a solar eclipse's day is the calendar day.
int MPSpecialNight(double now, double *when, int *super);
// The kind that goes with a full moon's name.
int MPKindOfName(const char *name);
// The time zones that have a place.
int MPZoneCount(void);
const char *MPZoneName(int index);
