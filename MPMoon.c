#include "MPMoon.h"
#include <math.h>
#include <stdio.h>
#include <time.h>
#include <string.h>
#include "MPZones.h"
#include "MPEffects.h"

static const double kRad = 3.14159265358979323846 / 180;

static double MPTurn(double degrees) {
	double d = fmod(degrees, 360);
	return d < 0 ? d + 360 : d;
}

// The Sun-Moon angle from the main terms of Meeus, "Astronomical Algorithms",
// chapters 25 and 47. Good to well within one photo step (about 3 hours).
double MPPhase(double unixTime) {
	double T = (unixTime / 86400 + 2440587.5 - 2451545.0) / 36525;
	double D = MPTurn(297.8501921 + 445267.1114034 * T - 0.0018819 * T * T) * kRad;   // mean elongation
	double M = MPTurn(357.5291092 + 35999.0502909 * T) * kRad;                        // Sun's anomaly
	double N = MPTurn(134.9633964 + 477198.8675055 * T + 0.0087414 * T * T) * kRad;   // Moon's anomaly
	double F = MPTurn(93.2720950 + 483202.0175233 * T) * kRad;
	double moon = 218.3164477 + 481267.88123421 * T
		+ 6.288774 * sin(N) + 1.274027 * sin(2 * D - N) + 0.658314 * sin(2 * D)
		+ 0.213618 * sin(2 * N) - 0.185116 * sin(M) - 0.114332 * sin(2 * F)
		+ 0.058793 * sin(2 * D - 2 * N) + 0.057066 * sin(2 * D - M - N)
		+ 0.053322 * sin(2 * D + N) + 0.045758 * sin(2 * D - M) - 0.040923 * sin(M - N)
		- 0.034720 * sin(D) - 0.030383 * sin(M + N);
	double sun = 280.46646 + 36000.76983 * T + 1.914602 * sin(M) + 0.019993 * sin(2 * M) - 0.00569;
	return MPTurn(moon - sun) / 360;
}

int MPFrame(double phase) {
	int n = (int)(phase * 232) % 232;       // 0..231
	if (n < 0) n += 232;
	return n | 1;
}

double MPLit(double phase) {
	return (1 - cos(2 * 180 * kRad * phase)) / 2;
}

void MPOutline(double phase, int steps, double *x, double *y) {
	// Waxing moons are lit on the right, waning ones on the left.
	double side = phase < 0.5 ? 1 : -1;
	double edge = cos(2 * 180 * kRad * phase);
	for (int i = 0; i < steps; i++) {
		double a = 180 * kRad * i / (steps - 1);
		x[i] = side * sin(a);                       // round edge, top to bottom
		y[i] = -cos(a);
		x[2 * steps - 1 - i] = side * edge * sin(a);    // shadow line, back up
		y[2 * steps - 1 - i] = -cos(a);
	}
}

double MPDiameter(double slider, double screenWidth) {
	// The original's sizing: 30 points up to the width of the screen.
	if (slider < 0) slider = 0;
	if (slider > 100) slider = 100;
	return slider * (screenWidth - 30) / 100 + 30;
}

double MPSlider(double diameter, double screenWidth) {
	double s = (diameter - 30) * 100 / (screenWidth - 30);
	return s < 0 ? 0 : s > 100 ? 100 : s;
}

static const double kMonth = 29.530589 * 86400;

double MPNextPhase(double unixTime, double target) {
	// How far the moon is past the target, from -0.5 to 0.5.
	double t = unixTime + fmod(target - MPPhase(unixTime) + 1, 1) * kMonth;
	for (int i = 0; i < 8; i++) {
		double past = MPPhase(t) - target;
		past -= floor(past + 0.5);
		t -= past * kMonth;
	}
	// The guess can settle on the one just gone.
	return t > unixTime ? t : MPNextPhase(unixTime + 2 * 86400, target);
}

// Main terms of Meeus chapter 47.
double MPDistance(double unixTime) {
	double T = (unixTime / 86400 + 2440587.5 - 2451545.0) / 36525;
	double D = MPTurn(297.8501921 + 445267.1114034 * T - 0.0018819 * T * T) * kRad;
	double M = MPTurn(357.5291092 + 35999.0502909 * T) * kRad;
	double N = MPTurn(134.9633964 + 477198.8675055 * T + 0.0087414 * T * T) * kRad;
	double F = MPTurn(93.2720950 + 483202.0175233 * T) * kRad;
	return 385000.56 - 20905.355 * cos(N) - 3699.111 * cos(2 * D - N) - 2955.968 * cos(2 * D)
		- 569.925 * cos(2 * N) + 48.888 * cos(M) - 3.149 * cos(2 * F) + 246.158 * cos(2 * D - 2 * N)
		- 152.138 * cos(2 * D - M - N) - 170.733 * cos(2 * D + N) - 204.586 * cos(2 * D - M)
		- 129.620 * cos(M - N) + 108.743 * cos(D) + 104.755 * cos(M + N);
}

const char *MPPhaseName(double phase) {
	// The four exact phases get about a day either side.
	const double near = 0.034;
	if (phase < near || phase > 1 - near) return "New Moon";
	if (phase < 0.25 - near) return "Waxing Crescent";
	if (phase < 0.25 + near) return "First Quarter";
	if (phase < 0.5 - near) return "Waxing Gibbous";
	if (phase < 0.5 + near) return "Full Moon";
	if (phase < 0.75 - near) return "Waning Gibbous";
	if (phase < 0.75 + near) return "Last Quarter";
	return "Waning Crescent";
}

// The September equinox, close enough to pick the nearest full moon.
static double MPEquinox(int year) {
	double days = 2451810.21715 + 365242.01767 * ((year - 2000) / 1000.0) - 2440587.5;
	return days * 86400;
}

static int MPIsHarvest(double fullTime) {
	time_t t = (time_t)fullTime;
	struct tm utc;
	gmtime_r(&t, &utc);
	return fabs(fullTime - MPEquinox(utc.tm_year + 1900)) <= kMonth / 2;
}

void MPFullName(double fullTime, char *out, int size) {
	static const char *months[] = { "Wolf", "Snow", "Worm", "Pink", "Flower", "Strawberry",
		"Buck", "Sturgeon", "Corn", "Hunter's", "Beaver", "Cold" };
	time_t t = (time_t)fullTime, before = (time_t)MPNextPhase(fullTime - kMonth - 2 * 86400, 0.5);
	struct tm now, last;
	localtime_r(&t, &now);
	localtime_r(&before, &last);
	const char *name = months[now.tm_mon];
	if (MPIsHarvest(fullTime)) name = "Harvest";
	else if (MPIsHarvest(before)) name = "Hunter's";
	// The second full moon in a calendar month.
	if (now.tm_mon == last.tm_mon) name = "Blue";
	double km = MPDistance(fullTime);
	const char *size_word = km < 362500 ? "Super " : km > 405000 ? "Micro " : "";
	snprintf(out, size, "%s%s Moon", size_word, name);
}

// How far the moon is above the height at which it counts as risen, in degrees.
static double MPRisen(double unixTime, double lat, double lon) {
	double days = unixTime / 86400 + 2440587.5 - 2451545.0, T = days / 36525;
	double D = MPTurn(297.8501921 + 445267.1114034 * T - 0.0018819 * T * T) * kRad;
	double M = MPTurn(357.5291092 + 35999.0502909 * T) * kRad;
	double N = MPTurn(134.9633964 + 477198.8675055 * T + 0.0087414 * T * T) * kRad;
	double F = MPTurn(93.2720950 + 483202.0175233 * T) * kRad;
	// Where it is along and above the ecliptic (Meeus chapter 47, main terms).
	double l = (218.3164477 + 481267.88123421 * T
		+ 6.288774 * sin(N) + 1.274027 * sin(2 * D - N) + 0.658314 * sin(2 * D)
		+ 0.213618 * sin(2 * N) - 0.185116 * sin(M) - 0.114332 * sin(2 * F)
		+ 0.058793 * sin(2 * D - 2 * N) + 0.057066 * sin(2 * D - M - N)
		+ 0.053322 * sin(2 * D + N) + 0.045758 * sin(2 * D - M)) * kRad;
	double b = (5.128122 * sin(F) + 0.280602 * sin(N + F) + 0.277693 * sin(N - F)
		+ 0.173237 * sin(2 * D - F) + 0.055413 * sin(2 * D - N + F)
		+ 0.046271 * sin(2 * D - N - F) + 0.032573 * sin(2 * D + F)) * kRad;
	double e = (23.4393 - 0.013 * T) * kRad;
	double ra = atan2(sin(l) * cos(e) - tan(b) * sin(e), cos(l));
	double dec = asin(sin(b) * cos(e) + cos(b) * sin(e) * sin(l));
	double hour = MPTurn(280.46061837 + 360.98564736629 * days + lon) * kRad - ra;
	double height = asin(sin(lat * kRad) * sin(dec) + cos(lat * kRad) * cos(dec) * cos(hour)) / kRad;
	// Parallax lifts the horizon; refraction and the moon's size lower it.
	return height - (0.7275 * asin(6378.14 / MPDistance(unixTime)) / kRad - 0.5667);
}

double MPNextRise(double unixTime, double lat, double lon) {
	double before = MPRisen(unixTime, lat, lon);
	for (double t = unixTime + 600; t <= unixTime + 2 * 86400; t += 600) {
		double now = MPRisen(t, lat, lon);
		if (before < 0 && now >= 0) {
			double low = t - 600, high = t;
			for (int i = 0; i < 12; i++) {
				double mid = (low + high) / 2;
				if (MPRisen(mid, lat, lon) < 0) low = mid;
				else high = mid;
			}
			return high;
		}
		before = now;
	}
	return 0;
}

int MPZonePlace(const char *zone, double *lat, double *lon) {
	for (unsigned i = 0; i < sizeof kZones / sizeof *kZones; i++) {
		if (strcmp(zone, kZones[i].name) == 0) {
			*lat = kZones[i].lat;
			*lon = kZones[i].lon;
			return 1;
		}
	}
	return 0;
}

// Meeus, "Astronomical Algorithms", chapter 54.
int MPEclipse(double when, int full) {
	double jd = when / 86400 + 2440587.5;
	double k = floor((jd - 2451550.09766) / 29.530588861 - (full ? 0.5 : 0) + 0.5) + (full ? 0.5 : 0);
	double T = k / 1236.85, E = 1 - 0.002516 * T;
	double M = (2.5534 + 29.10535670 * k) * kRad;
	double N = (201.5643 + 385.81693528 * k + 0.0107582 * T * T) * kRad;
	double F = 160.7108 + 390.67050284 * k - 0.0016118 * T * T;
	double node = (124.7746 - 1.56375588 * k) * kRad;
	if (fabs(sin(F * kRad)) > 0.36) return 0;
	double F1 = (F - 0.02665 * sin(node)) * kRad;
	double P = 0.2070 * E * sin(M) + 0.0024 * E * sin(2 * M) - 0.0392 * sin(N) + 0.0116 * sin(2 * N)
		- 0.0073 * E * sin(N + M) + 0.0067 * E * sin(N - M) + 0.0118 * sin(2 * F1);
	double Q = 5.2207 - 0.0048 * E * cos(M) + 0.0020 * E * cos(2 * M) - 0.3299 * cos(N)
		- 0.0060 * E * cos(N + M) + 0.0041 * E * cos(N - M);
	double gamma = fabs((P * cos(F1) + Q * sin(F1)) * (1 - 0.0048 * fabs(cos(F1))));
	double u = 0.0059 + 0.0046 * E * cos(M) - 0.0182 * cos(N) + 0.0004 * cos(2 * N) - 0.0005 * cos(M + N);
	if (!full) return gamma <= 1.5433 + u;
	if ((1.0128 - u - gamma) / 0.5450 >= 1) return 1;
	if (1.0128 - u - gamma > 0) return 2;
	return 1.5573 + u - gamma > 0 ? 3 : 0;
}

int MPKindOfName(const char *name) {
	static const struct { const char *word; int kind; } words[] = { { "Wolf", MPWolf }, { "Snow", MPSnow },
		{ "Worm", MPWorm }, { "Pink", MPPink }, { "Flower", MPFlower }, { "Strawberry", MPStrawberry },
		{ "Buck", MPBuck }, { "Sturgeon", MPSturgeon }, { "Corn", MPCorn }, { "Hunter", MPHunter },
		{ "Beaver", MPBeaver }, { "Cold", MPCold }, { "Harvest", MPHarvest }, { "Blue", MPBlue } };
	for (unsigned i = 0; i < sizeof words / sizeof *words; i++)
		if (strstr(name, words[i].word)) return words[i].kind;
	return -1;
}

static int MPSameDay(double a, double b) {
	time_t x = (time_t)a, y = (time_t)b;
	struct tm one, two;
	localtime_r(&x, &one);
	localtime_r(&y, &two);
	return one.tm_year == two.tm_year && one.tm_yday == two.tm_yday;
}

int MPSpecialNight(double now, double *when, int *super) {
	*super = 0;
	double dark = MPNextPhase(now - 2 * 86400, 0);
	if (MPSameDay(now, dark) && MPEclipse(dark, 0)) {
		*when = dark;
		return MPSolar;
	}
	double full = MPNextPhase(now - 2 * 86400, 0.5);
	// The evening closest to the exact full moon.
	if (!MPSameDay(now - 6 * 3600, full - 9 * 3600)) return -1;
	char name[48];
	MPFullName(full, name, sizeof name);
	*when = full;
	*super = strncmp(name, "Super", 5) == 0;
	int eclipse = MPEclipse(full, 1);
	return eclipse ? MPLunarTotal + eclipse - 1 : MPKindOfName(name);
}

int MPZoneCount(void) { return sizeof kZones / sizeof *kZones; }
const char *MPZoneName(int index) { return kZones[index].name; }
