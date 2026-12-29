// The full moon and eclipse animations, as plain shapes. The phone draws them
// with CoreGraphics and the tests with Pillow. The disc runs from 0 to 1.

enum {
	MPWolf, MPSnow, MPWorm, MPPink, MPFlower, MPStrawberry, MPBuck, MPSturgeon, MPCorn, MPHunter,
	MPBeaver, MPCold, MPHarvest, MPBlue, MPLunarTotal, MPLunarPartial, MPLunarShade, MPSolar,
	MPPlain,        // no picture of its own: a super moon preview
	MPKinds
};

typedef struct {
	void (*poly)(const double *xy, int points, int rgb, double alpha);
	void (*line)(double x1, double y1, double x2, double y2, double width, int rgb, double alpha);
	// Multiplies the moon by a colour inside a circle.
	void (*tint)(double x, double y, double r, int rgb, double amount);
} MPCanvas;

#define MP_SECONDS 3.0

// Draw the tint first, then the shapes, the shapes as one layer at MPEffectFade.
void MPEffectTint(int kind, double t, const MPCanvas *canvas);
void MPEffectShapes(int kind, double t, const MPCanvas *canvas);
double MPEffectFade(double t);
// How much bigger the moon gets, for super moons.
double MPEffectScale(int super, double t);
