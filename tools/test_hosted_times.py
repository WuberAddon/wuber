#!/usr/bin/env python3
"""tools/hosted-times.py: the times of a whole hosted run, and only of a whole one, become the list the shards are dealt by."""
import contextlib
import importlib.util
import io
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("hosted_times", os.path.join(HERE, "hosted-times.py"))
H = importlib.util.module_from_spec(spec)
spec.loader.exec_module(H)

RUN = {"times-1-of-2.txt": "1\t4.0\ta\n4\t2.0\tnew one\nof\t4\n", "times-2-of-2.txt": "2\t2.0\tb\n3\t1.0\ta #2\nof\t4\n"}


class Times(unittest.TestCase):
    def run_it(self, files, *extra):
        with tempfile.TemporaryDirectory() as d:
            for i, (name, text) in enumerate(files.items()):
                os.makedirs(os.path.join(d, "times-suite-%d" % i))
                with open(os.path.join(d, "times-suite-%d" % i, name), "w", newline="\n") as fh:
                    fh.write(text)
            fixture = os.path.join(d, "fixture.txt")
            with open(fixture, "w", newline="\n") as fh:
                fh.write("2.000\ta\n1.000\tb\n9.000\tgone\n")
            out = io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
                code = H.main([d, "--fixture", fixture, *extra])
            with open(fixture, newline="") as fh:
                return code, out.getvalue(), fh.read()

    def test_a_whole_run_is_written_in_order_in_the_old_seconds(self):
        code, said, text = self.run_it(RUN, "--write")
        self.assertEqual((code, text), (0, "2.000\ta\n1.000\tb\n0.500\ta #2\n1.000\tnew one\n"), said)

    def test_without_write_nothing_is_written(self):
        code, _, text = self.run_it(RUN)
        self.assertEqual((code, text), (0, "2.000\ta\n1.000\tb\n9.000\tgone\n"))

    def test_a_run_that_is_not_whole_is_refused(self):
        def bad(want, **change):
            files = {k.replace("_", "-") + ".txt": v for k, v in change.items()}
            code, said, text = self.run_it({k: v for k, v in {**RUN, **files}.items() if v is not None}, "--write")
            self.assertEqual((code, text), (2, "2.000\ta\n1.000\tb\n9.000\tgone\n"), said)
            self.assertIn(want, said)
        bad("only 1 of 2 shards", times_2_of_2=None)
        bad("did not finish", times_2_of_2="2\t2.0\tb\n")
        bad("two shards ran test 1", times_2_of_2="1\t2.0\ta\nof\t4\n")
        bad("3 of the 4 tests ran", times_2_of_2="2\t2.0\tb\nof\t4\n")
        bad("different lists", times_2_of_2="2\t2.0\tb\nof\t5\n")


if __name__ == "__main__":
    unittest.main(verbosity=1)
