# Checks the moon maths against the ephem library, every 7 hours from 2024 to 2040.
import ctypes, datetime as dt, math, os, subprocess, tempfile, time, ephem
here = os.path.dirname(os.path.abspath(__file__))
so = os.path.join(tempfile.mkdtemp(), "moon.so")
subprocess.check_call(["clang", "-shared", "-fPIC", "-Wall", "-Werror", os.path.join(here, "..", "MPMoon.c"), "-o", so, "-lm"])
m = ctypes.CDLL(so)
for f in ("MPPhase", "MPLit", "MPDiameter", "MPSlider"):
    getattr(m, f).restype = ctypes.c_double
m.MPPhase.argtypes = m.MPLit.argtypes = [ctypes.c_double]
m.MPFrame.argtypes = [ctypes.c_double]
m.MPDiameter.argtypes = m.MPSlider.argtypes = [ctypes.c_double, ctypes.c_double]
m.MPOutline.argtypes = [ctypes.c_double, ctypes.c_int, ctypes.POINTER(ctypes.c_double), ctypes.POINTER(ctypes.c_double)]

t, end, worst_lit, worst_phase, n = dt.datetime(2024, 1, 1), dt.datetime(2040, 1, 1), 0, 0, 0
while t < end:
    unix = t.replace(tzinfo=dt.timezone.utc).timestamp()
    moon, sun = ephem.Moon(t), ephem.Sun(t)
    truth = ((ephem.Ecliptic(moon, epoch=t).lon - ephem.Ecliptic(sun, epoch=t).lon) % (2 * math.pi)) / (2 * math.pi)
    d = abs(m.MPPhase(unix) - truth)
    worst_phase = max(worst_phase, min(d, 1 - d))
    worst_lit = max(worst_lit, abs(m.MPLit(m.MPPhase(unix)) - moon.phase / 100))
    t += dt.timedelta(hours=7); n += 1
print(f"{n} dates: worst phase error {worst_phase*29.53*24:.2f} hours, worst lit error {worst_lit*100:.2f}%")
assert worst_phase * 29.53 * 24 < 1 and worst_lit < 0.01

assert {m.MPFrame(i / 100000) for i in range(-10, 100010)} == set(range(1, 232, 2)), "frames must be exactly the files we ship"
assert m.MPFrame(0.5) in (115, 117)

def area(p):
    s = 400; x, y = (ctypes.c_double * (2*s))(), (ctypes.c_double * (2*s))()
    m.MPOutline(p, s, x, y)
    a = abs(sum(x[i]*y[(i+1) % (2*s)] - x[(i+1) % (2*s)]*y[i] for i in range(2*s))) / 2
    mid = sum(x) / (2*s)
    return a / math.pi, mid
for i in range(1, 100):
    a, mid = area(i / 100)
    assert abs(a - m.MPLit(i / 100)) < 0.002, ("drawn area", i)
    if i not in (50,):
        assert (mid > 0) == (i < 50), ("lit side", i)
assert abs(m.MPDiameter(14.5, 320) - 568/8) < 2 and abs(m.MPDiameter(14.5, 375) - 667/8) < 4
assert abs(m.MPSlider(m.MPDiameter(37, 320), 320) - 37) < 1e-9
print("PASS frames, drawn shape, lit side, sizes")
now = dt.datetime.now(dt.timezone.utc).timestamp()
print(f"Right now: {m.MPLit(m.MPPhase(now))*100:.0f}% lit, phase {m.MPPhase(now):.3f}")

m.MPNextPhase.restype = m.MPDistance.restype = ctypes.c_double
m.MPNextPhase.argtypes = [ctypes.c_double, ctypes.c_double]
m.MPDistance.argtypes = [ctypes.c_double]
os.environ["TZ"] = "America/Chicago"; time.tzset()
def unix(d): return d.replace(tzinfo=dt.timezone.utc).timestamp()
def name(t):
    out = ctypes.create_string_buffer(48); m.MPFullName(ctypes.c_double(t), out, 48); return out.value.decode()
when, worst, far, count, names = dt.datetime(2024, 1, 1), 0, 0, 0, {}
while when.year < 2040:
    truth = ephem.next_full_moon(when).datetime()
    mine = m.MPNextPhase(unix(when), 0.5)
    worst = max(worst, abs(mine - unix(truth)))
    moon = ephem.Moon(truth)
    far = max(far, abs(m.MPDistance(unix(truth)) - moon.earth_distance * ephem.meters_per_au / 1000))
    names[(truth - dt.timedelta(hours=6)).strftime("%Y-%m-%d")] = name(mine)
    when = truth + dt.timedelta(days=1); count += 1
print(f"{count} full moons: worst time error {worst/60:.0f} min, worst distance error {far:.0f} km")
assert worst < 3600 and far < 600
def on(day):
    t = unix(dt.datetime.fromisoformat(day))
    return name(m.MPNextPhase(t - 2 * 86400, 0.5))
# Known nights.
for day, want in (("2023-08-31T02:00", "Super Blue Moon"), ("2024-09-18T03:00", "Super Harvest Moon"),
                  ("2024-10-17T12:00", "Super Hunter's Moon"), ("2025-10-07T04:00", "Super Harvest Moon"), ("2024-08-19T18:00", "Super Sturgeon Moon"),
                  ("2026-01-03T10:00", "Super Wolf Moon"), ("2026-12-24T01:00", "Super Cold Moon"),
                  ("2025-09-07T18:00", "Corn Moon"), ("2026-05-31T09:00", "Micro Blue Moon")):
    assert on(day) == want, (day, on(day), want)
print("PASS full moon names")
upcoming = m.MPNextPhase(now, 0.5)
for i in range(13):
    print("  ", dt.datetime.fromtimestamp(upcoming).strftime("%a %d %b %Y %H:%M"), name(upcoming))
    upcoming = m.MPNextPhase(upcoming + 86400, 0.5)

m.MPNextRise.restype = ctypes.c_double
m.MPNextRise.argtypes = [ctypes.c_double] * 3
worst, n = 0, 0
for lat, lon in ((41.85, -87.65), (51.5, -0.12), (-33.87, 151.21), (1.29, 103.85), (34.05, -118.24)):
    when = dt.datetime(2026, 1, 1)
    while when.year < 2030:
        o = ephem.Observer(); o.lat, o.lon, o.date, o.pressure, o.horizon = str(lat), str(lon), when, 0, "-0:34"
        truth = unix(o.next_rising(ephem.Moon()).datetime())
        worst = max(worst, abs(m.MPNextRise(unix(when), lat, lon) - truth)); n += 1
        when += dt.timedelta(days=5, hours=7)
print(f"{n} moonrises in 5 cities: worst error {worst/60:.1f} min")
assert worst < 300
lat, lon = ctypes.c_double(), ctypes.c_double()
assert m.MPZonePlace(b"America/Chicago", ctypes.byref(lat), ctypes.byref(lon)) and abs(lat.value - 41.85) < .01
assert not m.MPZonePlace(b"Nowhere/Else", ctypes.byref(lat), ctypes.byref(lon))
o = ephem.Observer(); o.lat, o.lon = "41.85", "-87.65"
print("Next Chicago moonrise:", dt.datetime.fromtimestamp(m.MPNextRise(now, 41.85, -87.65)).strftime("%a %H:%M"))

m.MPSpecialNight.argtypes = [ctypes.c_double, ctypes.POINTER(ctypes.c_double), ctypes.POINTER(ctypes.c_int)]
# NASA's list for 2027 and 2028, less 18 July 2027: that one only grazes the
# outer shadow and can't be seen.
want = {"2027-02-06": "solar", "2027-02-20": 3, "2027-08-02": "solar", "2027-08-17": 3,
        "2028-01-12": 2, "2028-01-26": "solar", "2028-07-06": 2, "2028-07-22": "solar", "2028-12-31": 1}
got = {}
for target, full in ((0.0, 0), (0.5, 1)):
    t = unix(dt.datetime(2027, 1, 1))
    while True:
        t = m.MPNextPhase(t + 86400, target)
        day = dt.datetime.fromtimestamp(t, dt.timezone.utc)
        if day.year > 2028: break
        e = m.MPEclipse(ctypes.c_double(t), full)
        if e: got[day.strftime("%Y-%m-%d")] = e if full else "solar"
assert got == want, got
print("PASS eclipses 2027-2028 match NASA, bar the unseeable one")
def tonight(day):
    when, sup = ctypes.c_double(), ctypes.c_int()
    return m.MPSpecialNight(unix(dt.datetime.fromisoformat(day)), ctypes.byref(when), ctypes.byref(sup)), sup.value
# Times are UTC; the zone here is Chicago.
for day, kind in (("2027-01-22T02:00", 0), ("2027-01-21T02:00", -1), ("2027-02-06T18:00", 17), ("2027-08-02T15:00", 17),
                  ("2028-01-12T03:00", 15), ("2029-01-01T03:00", 14), ("2027-05-01T18:00", -1)):
    assert tonight(day)[0] == kind, (day, tonight(day), kind)
assert tonight("2027-01-22T02:00")[1] == 1
print("PASS the right animation on the right night")
# Every full moon of 2027 and 2028 has a picture.
t = unix(dt.datetime(2027, 1, 1))
while True:
    t = m.MPNextPhase(t + 86400, 0.5)
    if dt.datetime.fromtimestamp(t).year > 2028: break
    assert m.MPKindOfName(name(t).encode()) >= 0, name(t)
print("PASS every full moon in 2027-2028 has an animation; New Year's Eve 2028 is", name(m.MPNextPhase(unix(dt.datetime(2028, 12, 20)), 0.5)))
