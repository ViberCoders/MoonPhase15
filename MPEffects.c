#include "MPEffects.h"
#include <math.h>

static const double kPi = 3.14159265358979323846;

static double ease(double a) {
	a = a < 0 ? 0 : a > 1 ? 1 : a;
	return a * a * (3 - 2 * a);
}

double MPEffectFade(double t) { return ease(t / .15) * ease((1 - t) / .15); }

double MPEffectScale(int super, double t) { return super ? 1 + 0.12 * sin(kPi * t) : 1; }

// A repeatable 0..1 number for scattering things about.
static double chance(int i) {
	double v = sin(i * 127.1 + 311.7) * 43758.5453;
	return v - floor(v);
}

static void oval(const MPCanvas *c, double x, double y, double rx, double ry, double turn, int rgb, double alpha) {
	double p[64], s = sin(turn), k = cos(turn);
	for (int i = 0; i < 32; i++) {
		double a = 2 * kPi * i / 32, u = rx * cos(a), v = ry * sin(a);
		p[2 * i] = x + u * k - v * s;
		p[2 * i + 1] = y + u * s + v * k;
	}
	c->poly(p, 32, rgb, alpha);
}

static void dot(const MPCanvas *c, double x, double y, double r, int rgb, double alpha) {
	oval(c, x, y, r, r, 0, rgb, alpha);
}

static void roundBox(const MPCanvas *c, double x, double y, double w, double h, double r, int rgb) {
	double p[80];
	const double cx[4] = { x + w - r, x + r, x + r, x + w - r }, cy[4] = { y + h - r, y + h - r, y + r, y + r };
	int n = 0;
	for (int corner = 0; corner < 4; corner++) {
		for (int i = 0; i < 10; i++) {
			double a = (corner + i / 9.0) * kPi / 2;
			p[n++] = cx[corner] + r * cos(a);
			p[n++] = cy[corner] + r * sin(a);
		}
	}
	c->poly(p, n / 2, rgb, 1);
}

// Draws a shape given as points, moved down by dy.
static void shape(const MPCanvas *c, const double *xy, int points, double dy, int rgb) {
	double p[128];
	for (int i = 0; i < points; i++) {
		p[2 * i] = xy[2 * i];
		p[2 * i + 1] = xy[2 * i + 1] + dy;
	}
	c->poly(p, points, rgb, 1);
}

// Part of a line: from the start to "grown" of the way.
static void grow(const MPCanvas *c, double x1, double y1, double x2, double y2, double grown, double w, int rgb) {
	if (grown <= 0) return;
	if (grown > 1) grown = 1;
	c->line(x1, y1, x1 + (x2 - x1) * grown, y1 + (y2 - y1) * grown, w, rgb, 1);
}

static void ripple(const MPCanvas *c, double x, double y, double age, int rgb) {
	if (age <= 0 || age >= 1) return;
	double rx = .05 + .3 * age, ry = rx * .28;
	for (int i = 0; i < 24; i++) {
		double a = 2 * kPi * i / 24, b = 2 * kPi * (i + 1) / 24;
		c->line(x + rx * cos(a), y + ry * sin(a), x + rx * cos(b), y + ry * sin(b), .016, rgb, 1 - age);
	}
}

void MPEffectTint(int kind, double t, const MPCanvas *c) {
	double f = MPEffectFade(t);
	// How far the Earth's shadow has come across and gone again.
	double in = ease(t / .4) * ease((1 - t) / .2);
	switch (kind) {
	case MPWolf: c->tint(.5, .5, .75, 0x7884c8, .7 * f); break;
	case MPPink: c->tint(.5, .5, .75, 0xffb0cc, .8 * f); break;
	case MPSturgeon: c->tint(.5, .5, .75, 0x8cc8dc, .8 * f); break;
	case MPHunter: c->tint(.5, .5, .75, 0xff9a5a, .8 * f); break;
	case MPCold: c->tint(.5, .5, .75, 0xaadcff, .85 * f); break;
	case MPHarvest: c->tint(.5, .5, .75, 0xff9628, .95 * f); break;
	case MPBlue: c->tint(.5, .5, .75, 0x4682ff, .9 * f); break;
	case MPLunarTotal: c->tint(1.9 - 1.4 * in, .5, .85, 0xc84620, .95); break;
	case MPLunarPartial: c->tint(1.9 - .85 * in, .25, .75, 0x6e2a1c, .92); break;
	case MPLunarShade: c->tint(1.9 - 1.0 * in, .4, .75, 0x8c8ca0, .75); break;
	}
}

static void wolf(const MPCanvas *c, double t) {
	static const double body[] = { .30,.86, .33,.70, .38,.60, .44,.52, .47,.43, .48,.36, .45,.27, .53,.32, .57,.28,
		.67,.15, .70,.19, .62,.28, .68,.27, .66,.31, .60,.37, .59,.45, .61,.56, .59,.68, .60,.82, .66,.86,
		.53,.86, .52,.74, .48,.86 };
	static const double tail[] = { .34,.86, .18,.84, .12,.74, .15,.72, .23,.79, .36,.76 };
	static const double hill[] = { 0,1, 0,.92, .25,.855, .5,.84, .75,.855, 1,.92, 1,1 };
	double down = .6 * (1 - ease(t / .35));
	shape(c, body, 23, down, 0x141022);
	shape(c, tail, 6, down, 0x141022);
	shape(c, hill, 7, down, 0x141022);
	// The howl.
	for (int k = 0; k < 3; k++) {
		double age = (t - .4 - .13 * k) / .35;
		if (age <= 0 || age >= 1) continue;
		double r = .06 + .16 * age;
		for (int i = 0; i < 6; i++) {
			double a = -1.5 + i * .2, b = a + .2;
			c->line(.69 + r * cos(a), .16 + r * sin(a), .69 + r * cos(b), .16 + r * sin(b), .018, 0xffffff, 1 - age);
		}
	}
}

static void snow(const MPCanvas *c, double t) {
	for (int i = 0; i < 46; i++) {
		double r = .008 + .013 * chance(i + 200);
		double y = fmod(chance(i + 100) + t * (.5 + r * 25), 1.1) - .05;
		double x = chance(i) + .03 * sin(2 * kPi * (t * 1.5 + chance(i + 300)));
		dot(c, x, y, r, 0xffffff, 1);
	}
}

static void worm(const MPCanvas *c, double t) {
	double head = ease(t / .9);
	for (int i = 34; i >= 0; i--) {
		double u = head - i * .0075;
		if (u < 0) continue;
		double a = u * 2 * kPi * 2.6, r = .47 - .43 * u;
		double x = .5 + r * cos(a), y = .5 + r * sin(a);
		dot(c, x, y, .040 - i * .00045, i % 5 ? 0xe8828c : 0xcd6070, 1);
		if (i == 0) {
			for (int s = -1; s <= 1; s += 2) dot(c, x + s * .015, y - .015, .009, 0x1e141e, 1);
		}
	}
}

static void pink(const MPCanvas *c, double t) {
	for (int i = 0; i < 18; i++) {
		double x = fmod(chance(i) + t * (.35 + .3 * chance(i + 40)), 1.2) - .1;
		double y = fmod(chance(i + 80) + t * (.45 + .3 * chance(i + 120)), 1.2) - .1;
		double turn = 2 * kPi * (chance(i + 160) + t * (i % 2 ? .9 : -.9));
		oval(c, x, y, .055, .03, turn, i % 3 ? 0xff8fbc : 0xffd1e3, 1);
	}
}

static void flower(const MPCanvas *c, double t) {
	double open = ease(t / .6), turn = .5 * ease(t);
	for (int ring = 0; ring < 2; ring++) {
		for (int i = 0; i < 8; i++) {
			double a = 2 * kPi * i / 8 + ring * kPi / 8 + turn;
			double out = (ring ? .13 : .2) * open;
			oval(c, .5 + out * cos(a), .5 + out * sin(a), (ring ? .14 : .2) * open, (ring ? .065 : .09) * open, a,
				ring ? 0xf2e8ff : 0xb27cf5, 1);
		}
	}
	dot(c, .5, .5, .09 * open, 0xffc83c, 1);
	for (int i = 0; i < 7; i++) {
		double a = 2 * kPi * i / 7;
		dot(c, .5 + .045 * open * cos(a), .5 + .045 * open * sin(a), .012 * open, 0xd98c12, 1);
	}
}

static void strawberry(const MPCanvas *c) {
	dot(c, .5, .5, .52, 0xde283a, 1);
	for (int row = 0; row < 5; row++) {
		for (int col = 0; col < 6; col++) {
			oval(c, col * .17 + (row % 2 ? .085 : 0) + .08, .34 + row * .13, .015, .023, 0, 0xffd65a, 1);
		}
	}
	for (int k = -2; k <= 2; k++) {
		double a = kPi / 2 + k * .66;
		double p[] = { .42,.07, .5 + .24 * cos(a), .07 + .2 * sin(a), .58,.07 };
		c->poly(p, 3, 0x3ea048, 1);
	}
	oval(c, .5, .08, .11, .05, 0, 0x3ea048, 1);
	c->line(.5, .02, .5, .08, .04, 0x608232, 1);
}

static void buck(const MPCanvas *c, double t) {
	double g = ease(t / .7) * 3;      // main beam, then the points
	for (int s = -1; s <= 1; s += 2) {
		const int ink = 0x5a3a1e;
		grow(c, .5 + s * .06, .86, .5 + s * .24, .64, g, .065, ink);
		grow(c, .5 + s * .24, .64, .5 + s * .32, .42, g - 1, .055, ink);
		grow(c, .5 + s * .32, .42, .5 + s * .24, .19, g - 2, .042, ink);
		grow(c, .5 + s * .17, .74, .5 + s * .07, .56, g - 1, .040, ink);
		grow(c, .5 + s * .27, .56, .5 + s * .13, .38, g - 1.5, .038, ink);
		grow(c, .5 + s * .32, .42, .5 + s * .43, .26, g - 2, .036, ink);
	}
}

static void sturgeon(const MPCanvas *c, double t) {
	double u = (t - .15) / .65;       // the leap
	ripple(c, .22, .76, t / .45, 0xffffff);
	ripple(c, .78, .76, (t - .75) / .25, 0xffffff);
	for (int i = 0; i < 3; i++) {
		for (int k = 0; k < 20; k++) {
			double x = k / 20.0, y = .76 + i * .07;
			c->line(x, y + .015 * sin(x * 18 + t * 9 + i), x + .05, y + .015 * sin((x + .05) * 18 + t * 9 + i), .016, 0x3c78a0, 1);
		}
	}
	if (u <= 0 || u >= 1) return;
	double x = .18 + .64 * u, y = .78 - 1.9 * u * (1 - u), turn = atan2(-1.9 * (1 - 2 * u), .64);
	double s = sin(turn), k = cos(turn);
	static const double fish[] = { .17,0, .11,-.035, .02,-.055, -.03,-.095, -.05,-.05, -.11,-.025, -.18,-.08,
		-.15,0, -.17,.05, -.10,.025, -.02,.05, .09,.035 };
	double p[24];
	for (int i = 0; i < 12; i++) {
		p[2 * i] = x + fish[2 * i] * k - fish[2 * i + 1] * s;
		p[2 * i + 1] = y + fish[2 * i] * s + fish[2 * i + 1] * k;
	}
	c->poly(p, 12, 0x2f4a5c, 1);
	dot(c, x + .11 * k, y + .11 * s, .012, 0xffffff, 1);
}

static void corn(const MPCanvas *c, double t) {
	double peel = ease((t - .15) / .5);
	oval(c, .5, .47, .17, .35, 0, 0xf7c531, 1);
	for (int row = -5; row <= 5; row++) {
		for (int col = -2; col <= 2; col++) {
			double x = col * .058, y = row * .058;
			if (x * x / (.14 * .14) + y * y / (.33 * .33) < 1) oval(c, .5 + x, .47 + y, .024, .024, 0, 0xffe27a, 1);
		}
	}
	for (int s = -1; s <= 1; s += 2) {
		// A husk leaf, hinged at the foot, falling open.
		double a = s * peel * .9, sn = sin(a), cs = cos(a);
		double leaf[] = { 0,0, s * .17,-.12, s * .21,-.34, s * .14,-.52, s * .06,-.66, s * .03,-.42, -s * .03,-.20 };
		double p[14];
		for (int i = 0; i < 7; i++) {
			p[2 * i] = .5 + leaf[2 * i] * cs - leaf[2 * i + 1] * sn;
			p[2 * i + 1] = .88 + leaf[2 * i] * sn + leaf[2 * i + 1] * cs;
		}
		c->poly(p, 7, s < 0 ? 0x6aa83c : 0x548c2e, 1);
	}
	c->line(.5, .86, .5, .97, .05, 0x548c2e, 1);
}

static void hunter(const MPCanvas *c, double t) {
	double x = -.45 + 2.0 * ease(t), y = .62 - .24 * ease(t);
	double a = atan2(-.24, 2.0), k = cos(a), s = sin(a);
	const int ink = 0x2a170c;
	#define AX(u, v) (x + (u) * k - (v) * s)
	#define AY(u, v) (y + (u) * s + (v) * k)
	c->line(AX(-.28, 0), AY(-.28, 0), AX(.18, 0), AY(.18, 0), .028, ink, 1);
	double head[] = { AX(.30, 0), AY(.30, 0), AX(.16, -.07), AY(.16, -.07), AX(.18, 0), AY(.18, 0), AX(.16, .07), AY(.16, .07) };
	c->poly(head, 4, ink, 1);
	for (int i = 0; i < 3; i++) {
		double u = -.28 + .06 * i;
		for (int side = -1; side <= 1; side += 2)
			c->line(AX(u, 0), AY(u, 0), AX(u - .08, side * .075), AY(u - .08, side * .075), .025, ink, 1);
	}
}

static void beaver(const MPCanvas *c, double t) {
	// Lifts, then slaps the water.
	double a = -1.15 * ease(t / .3) * (1 - ease((t - .34) / .08));
	double k = cos(a), s = sin(a), px = .16, py = .70;
	ripple(c, .6, .74, (t - .42) / .4, 0xffffff);
	ripple(c, .6, .74, (t - .54) / .4, 0xffffff);
	ripple(c, .6, .74, (t - .66) / .34, 0xffffff);
	oval(c, px + .42 * k, py + .42 * s, .30, .13, a, 0x6b4226, 1);
	for (int i = -3; i <= 3; i++) {
		for (int dir = -1; dir <= 1; dir += 2) {
			double u = .42 + i * .065;
			double x1 = u - .04, v1 = -dir * .08, x2 = u + .04, v2 = dir * .08;
			c->line(px + x1 * k - v1 * s, py + x1 * s + v1 * k, px + x2 * k - v2 * s, py + x2 * s + v2 * k, .008, 0x3f2412, 1);
		}
	}
	c->line(px - .1, py, px + .14 * k, py + .14 * s, .09, 0x8a5a36, 1);
}

static void cold(const MPCanvas *c, double t) {
	double g = ease(t / .75);
	for (int i = 0; i < 9; i++) {
		double a = 2 * kPi * i / 9 + .2, len = .26 + .14 * chance(i + 7);
		double x1 = .5 + .5 * cos(a), y1 = .5 + .5 * sin(a), x2 = .5 + (.5 - len) * cos(a), y2 = .5 + (.5 - len) * sin(a);
		grow(c, x1, y1, x2, y2, g, .016, 0xffffff);
		for (int b = 1; b <= 3; b++) {
			double at = b / 4.0, bx = x1 + (x2 - x1) * at, by = y1 + (y2 - y1) * at, l = len * .38 * (1 - at * .5);
			for (int side = -1; side <= 1; side += 2) {
				double d = a + kPi + side * .8;
				grow(c, bx, by, bx + l * cos(d), by + l * sin(d), (g - at) * 3, .011, 0xffffff);
			}
		}
	}
}

static void star(const MPCanvas *c, double x, double y, double r) {
	double w = r * .18;
	double p[] = { x, y - r, x + w, y - w, x + r, y, x + w, y + w, x, y + r, x - w, y + w, x - r, y, x - w, y - w };
	c->poly(p, 8, 0xffffff, 1);
}

static void blue(const MPCanvas *c, double t) {
	static const double at[][3] = { { .25, .3, 0 }, { .72, .22, .3 }, { .62, .7, .55 }, { .3, .72, .75 } };
	for (int i = 0; i < 4; i++) {
		double k = sin(2 * kPi * (t * 2 + at[i][2]));
		if (k > .1) star(c, at[i][0], at[i][1], .085 * k);
	}
}

static void harvest(const MPCanvas *c, double t) {
	for (int i = 0; i < 6; i++) {
		double x = .2 + .11 * i, sway = .03 * sin(2 * kPi * t * 1.5 + i * .7), top = 1 - (.34 + .08 * (i % 3));
		c->line(x, 1, x + sway, top, .015, 0x5c3010, 1);
		for (int j = 0; j < 5; j++) {
			double y = top + j * .045;
			for (int s = -1; s <= 1; s += 2) c->line(x + sway, y + .03, x + sway + s * .035, y - .015, .02, 0x5c3010, 1);
		}
	}
}

// Eclipse glasses: they drop on, a glint passes, they lift off.
static void solar(const MPCanvas *c, double t) {
	double y = .36 - .6 * (1 - ease(t / .25)) - .6 * ease((t - .85) / .15);
	roundBox(c, .07, y, .86, .24, .05, 0x70c8ff);
	roundBox(c, .085, y + .015, .83, .21, .04, 0x8f54e8);
	double g = fmod(t * 2.2 + .35, 1.6);
	for (int i = 0; i < 2; i++) {
		double x = .13 + .42 * i;
		roundBox(c, x, y + .045, .32, .15, .035, 0x121216);
		if (g < 1.5) c->line(x + .09 + g * .12, y + .06, x + .04 + g * .12, y + .18, .018, 0xffffff, .45);
	}
}

void MPEffectShapes(int kind, double t, const MPCanvas *c) {
	switch (kind) {
	case MPWolf: wolf(c, t); break;
	case MPSnow: snow(c, t); break;
	case MPWorm: worm(c, t); break;
	case MPPink: pink(c, t); break;
	case MPFlower: flower(c, t); break;
	case MPStrawberry: strawberry(c); break;
	case MPBuck: buck(c, t); break;
	case MPSturgeon: sturgeon(c, t); break;
	case MPCorn: corn(c, t); break;
	case MPHunter: hunter(c, t); break;
	case MPBeaver: beaver(c, t); break;
	case MPCold: cold(c, t); break;
	case MPHarvest: harvest(c, t); break;
	case MPBlue: blue(c, t); break;
	case MPSolar: solar(c, t); break;
	}
}
