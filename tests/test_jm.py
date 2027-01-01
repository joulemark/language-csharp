import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("jm", Path(__file__).resolve().parent.parent / "scripts" / "jm.py")
jm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(jm)


class Registry(unittest.TestCase):
    def test_rejects_unsafe_names(self):
        for value in ("../x", "a b", "a;b", "", "A"):
            with self.assertRaises(SystemExit):
                jm.name(value)

    def test_rejects_paths_outside_the_base(self):
        with self.assertRaises(SystemExit):
            jm.inside(jm.ROOT, "../x")

    def test_compares_numbers_with_tolerance(self):
        self.assertTrue(jm.numbers_equal("-0.1690751640\n", "-0.169075164\n", 1e-8))
        self.assertFalse(jm.numbers_equal("-0.17\n", "-0.169075164\n", 1e-8))
        self.assertFalse(jm.numbers_equal("1\n2\n", "1\n", 1e-8))


if __name__ == "__main__":
    unittest.main()
