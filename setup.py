"""Ship layout.json inside the wheel.

An installed runtime has no checkout around it, so `fleet_guards.runtime.layout(source_root=<package>)`
needs the repository's layout.json beside the package. It is copied at build time from the one
file at the repository root; there is no second copy in the source tree.
"""
from pathlib import Path

from setuptools import setup
from setuptools.command.build_py import build_py


class BuildPy(build_py):
    def run(self):
        super().run()
        source = Path(__file__).resolve().parent / "layout.json"
        target = Path(self.build_lib) / "background_task_core" / "layout.json"
        target.write_bytes(source.read_bytes())


setup(cmdclass={"build_py": BuildPy})
