// n-body: specification in joulemark/samples, tasks/n-body/README.md
using System;
using System.Globalization;

internal sealed class Body
{
    public double X, Y, Z, Vx, Vy, Vz, Mass;

    public Body(double x, double y, double z, double vx, double vy, double vz, double mass)
    {
        X = x; Y = y; Z = z; Vx = vx; Vy = vy; Vz = vz; Mass = mass;
    }
}

internal static class Program
{
    private const double Pi = 3.141592653589793;
    private const double SolarMass = 4 * Pi * Pi;
    private const double Days = 365.24;

    private static readonly Body[] Bodies =
    {
        new Body(0, 0, 0, 0, 0, 0, SolarMass),
        new Body(4.84143144246472090230e+00, -1.16032004402742838667e+00, -1.03622044471123109046e-01,
     1.66007664274403694446e-03 * Days, 7.69901118419740425324e-03 * Days, -6.90460016972063023101e-05 * Days,
     9.54791938424326608520e-04 * SolarMass),
        new Body(8.34336671824457987394e+00, 4.12479856412430479406e+00, -4.03523417114321381049e-01,
     -2.76742510726862411508e-03 * Days, 4.99852801234917238300e-03 * Days, 2.30417297573763929095e-05 * Days,
     2.85885980666130812415e-04 * SolarMass),
        new Body(1.28943695621391309888e+01, -1.51111514016986304036e+01, -2.23307578892655723434e-01,
     2.96460137564761618235e-03 * Days, 2.37847173959480950905e-03 * Days, -2.96589568540237561939e-05 * Days,
     4.36624404335156298450e-05 * SolarMass),
        new Body(1.53796971148509165022e+01, -2.59193146099879641042e+01, 1.79258772950371181309e-01,
     2.68067772490389322440e-03 * Days, 1.62824170038242295068e-03 * Days, -9.51592254519715870471e-05 * Days,
     5.15138902046611451319e-05 * SolarMass),
    };

    private static void OffsetMomentum()
    {
        double px = 0, py = 0, pz = 0;
        foreach (var b in Bodies)
        {
            px += b.Vx * b.Mass;
            py += b.Vy * b.Mass;
            pz += b.Vz * b.Mass;
        }
        Bodies[0].Vx = -px / SolarMass;
        Bodies[0].Vy = -py / SolarMass;
        Bodies[0].Vz = -pz / SolarMass;
    }

    private static double Energy()
    {
        double e = 0;
        for (var i = 0; i < Bodies.Length; i++)
        {
            var b = Bodies[i];
            e += 0.5 * b.Mass * (b.Vx * b.Vx + b.Vy * b.Vy + b.Vz * b.Vz);
            for (var j = i + 1; j < Bodies.Length; j++)
            {
                double dx = b.X - Bodies[j].X, dy = b.Y - Bodies[j].Y, dz = b.Z - Bodies[j].Z;
                e -= b.Mass * Bodies[j].Mass / Math.Sqrt(dx * dx + dy * dy + dz * dz);
            }
        }
        return e;
    }

    private static void Advance(double dt)
    {
        for (var i = 0; i < Bodies.Length; i++)
        {
            for (var j = i + 1; j < Bodies.Length; j++)
            {
                Body a = Bodies[i], b = Bodies[j];
                double dx = a.X - b.X, dy = a.Y - b.Y, dz = a.Z - b.Z;
                var d2 = dx * dx + dy * dy + dz * dz;
                var mag = dt / (d2 * Math.Sqrt(d2));
                a.Vx -= dx * b.Mass * mag;
                a.Vy -= dy * b.Mass * mag;
                a.Vz -= dz * b.Mass * mag;
                b.Vx += dx * a.Mass * mag;
                b.Vy += dy * a.Mass * mag;
                b.Vz += dz * a.Mass * mag;
            }
        }
        foreach (var b in Bodies)
        {
            b.X += dt * b.Vx;
            b.Y += dt * b.Vy;
            b.Z += dt * b.Vz;
        }
    }

    private static void Print(double value) => Console.WriteLine(value.ToString("F9", CultureInfo.InvariantCulture));

    private static int Main(string[] args)
    {
        if (args.Length != 1 || !int.TryParse(args[0], NumberStyles.None, CultureInfo.InvariantCulture, out var steps)
            || steps < 1 || steps > 1000000000)
        {
            return 2;
        }

        OffsetMomentum();
        Print(Energy());
        for (var s = 0; s < steps; s++)
        {
            Advance(0.01);
        }
        Print(Energy());
        return 0;
    }
}
