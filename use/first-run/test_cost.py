import csv
import math
import tempfile
import unittest
from pathlib import Path

from cost import CPU, comparison, estimate, samples


class CostTests(unittest.TestCase):
    def test_case_and_boundaries(self):
        self.assertEqual(comparison("spark"), ("g6.2xlarge", 129.135, 43.122))
        for case, cpu, gpu in (
            ("position", 77.421, 25.952),
            ("vector", 81.537, 27.591),
            ("equality", 82.562, 27.038),
        ):
            self.assertEqual(comparison(case), ("g6e.4xlarge", cpu, gpu))

    def test_break_even_and_extra_time(self):
        self.assertEqual(estimate(3600, 1800, 1, 2), (1, 1, 0, 1800))
        self.assertGreater(estimate(3600, 1800, 1, 2, 1)[2], 0)
        self.assertLess(estimate(3600, 1700, 1, 2)[2], 0)

    def test_invalid_input(self):
        for rate in (0, -1, math.inf, math.nan):
            with self.assertRaises(ValueError):
                estimate(10, 5, 1.0, rate)
        with self.assertRaises(ValueError):
            estimate(10, 5, 1.0, 2.0, -1)

    def test_invalid_csv(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "spark" / CPU / "spark.csv"
            path.parent.mkdir(parents=True)
            for answer, times in (("wrong", ["1"]), ("same", ["nan"]), ("same", ["1", "1"])):
                with path.open("w", newline="") as stream:
                    writer = csv.writer(stream)
                    writer.writerow("workload arm run seconds answer engine instance".split())
                    for seconds in times:
                        writer.writerow(["case", "cpu", "0", seconds, answer, "spark", CPU])
                with self.assertRaises(ValueError):
                    samples(Path(tmp), "spark", CPU, "case", "cpu", len(times))
