"""
PPK processor: interfaces with RTKLIB (rnx2rtkp or rtkpost) to compute
corrected trajectory from rover + base RINEX files.

rnx2rtkp (CLI, Linux/apt) uses direct command-line flags.
rtkpost  (GUI backend, Windows) uses a config file with -k.
Both are detected automatically.
"""

import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Callable


# Config file template used only when rtkpost (not rnx2rtkp) is the backend
RTKPOST_CONF_TEMPLATE = """\
pos1-posmode       =kinematic
pos1-frequency     =l1+l2
pos1-soltype       ={soltype}
pos1-elmask        =15
pos1-ionoopt       =brdc
pos1-tropopt       =saas
pos1-sateph        =brdc
pos1-navsys        =63
pos2-armode        =continuous
pos2-gloarmode     =on
pos2-arthres       =3
pos2-arminfix      =10
pos2-aroutcnt      =5
pos2-maxage        =30
pos2-slipthres     =0.05
out-solformat      =llh
out-outhead        =on
out-outopt         =on
out-timesys        =gpst
out-timeform       =hms
out-timendec       =3
out-degform        =deg
out-height         =ellipsoidal
misc-timeinterp    =on
ant2-postype       =llh
ant2-pos1          ={base_lat}
ant2-pos2          ={base_lon}
ant2-pos3          ={base_alt}
"""


class PPKProcessor:
    def __init__(self, log_callback: Callable[[str], None] | None = None):
        self.log = log_callback or print
        self.rtkpost_path = self._find_binary()

    def _find_binary(self) -> str | None:
        # Prefer rnx2rtkp (CLI, available in Linux apt package)
        # Fall back to rtkpost (GUI backend, common on Windows)
        for name in ["rnx2rtkp", "rnx2rtkp.exe", "rtkpost", "rtkpost.exe"]:
            found = shutil.which(name)
            if found:
                return found

        for p in [
            "/usr/bin/rnx2rtkp",
            "/usr/local/bin/rnx2rtkp",
            "/usr/bin/rtkpost",
            "/usr/local/bin/rtkpost",
            "/opt/rtklib/bin/rnx2rtkp",
            r"C:\RTKLIB\bin\rtkpost.exe",
            r"C:\Program Files\RTKLIB\rtkpost.exe",
        ]:
            if Path(p).exists():
                return p
        return None

    @property
    def is_rtklib_available(self) -> bool:
        return self.rtkpost_path is not None

    @property
    def binary_name(self) -> str:
        if self.rtkpost_path is None:
            return ""
        return Path(self.rtkpost_path).stem   # "rnx2rtkp" or "rtkpost"

    def set_rtkpost_path(self, path: str) -> None:
        self.rtkpost_path = path

    def process(
        self,
        rover_obs: str,
        base_obs: str,
        nav_files: list[str],
        output_pos: str,
        base_lat: float = 0.0,
        base_lon: float = 0.0,
        base_alt: float = 0.0,
        use_combined_forward_backward: bool = True,
    ) -> bool:
        """
        Run RTKLIB to generate a PPK trajectory (.pos file).

        Parameters
        ----------
        rover_obs        : RINEX observation file from the drone
        base_obs         : RINEX observation file from the base station
        nav_files        : Navigation / ephemeris files (.nav, .hnav, .gnav, .sp3 …)
        output_pos       : Output path for the .pos solution file
        base_lat/lon/alt : Known WGS84 coordinates of the base station.
                           Leave at 0 to let RTKLIB estimate from RINEX header.
        use_combined_forward_backward : Combined (forward+backward) solution
                           gives the best fix ratio — recommended for PPK.
        """
        if not self.is_rtklib_available:
            self.log("ERROR: RTKLIB no encontrado. Instala con: sudo apt install rtklib")
            return False

        self.log(f"Usando: {self.rtkpost_path}  ({self.binary_name})")

        if "rnx2rtkp" in self.binary_name:
            return self._run_rnx2rtkp(
                rover_obs, base_obs, nav_files, output_pos,
                base_lat, base_lon, base_alt,
                use_combined_forward_backward,
            )
        else:
            return self._run_rtkpost(
                rover_obs, base_obs, nav_files, output_pos,
                base_lat, base_lon, base_alt,
                use_combined_forward_backward,
            )

    # ── rnx2rtkp (Linux CLI) ────────────────────────────────────────────────

    def _run_rnx2rtkp(
        self, rover, base, navs, output,
        base_lat, base_lon, base_alt, combined,
    ) -> bool:
        """
        rnx2rtkp flag reference:
          -p 2      kinematic positioning mode
          -f 2      L1+L2 dual frequency
          -c        combined (forward+backward) solution
          -m 15     elevation mask 15°
          -v 3.0    AR validation threshold
          -t        timestamp format: yyyy/mm/dd hh:mm:ss.sss
          -sys G,R,E,C,J  enable GPS+GLONASS+Galileo+BeiDou+QZSS
          -l lat lon hgt   known base coordinates
          -o file   output .pos file
        """
        cmd = [
            self.rtkpost_path,
            "-p", "2",            # kinematic
            "-f", "2",            # L1+L2
            "-m", "15",           # elevation mask
            "-v", "3.0",          # AR threshold
            "-t",                 # readable timestamps
            "-sys", "G,R,E,C,J", # all constellations (L1/L2 supports them)
            "-o", output,
        ]

        if combined:
            cmd.append("-c")      # combined forward+backward

        # Base coordinates (if provided; otherwise RTKLIB uses RINEX header)
        if base_lat != 0.0 or base_lon != 0.0:
            cmd += ["-l", f"{base_lat:.10f}", f"{base_lon:.10f}", f"{base_alt:.4f}"]

        # Input files: rover first, then base, then nav files
        cmd += [rover, base] + navs

        return self._execute(cmd, output)

    # ── rtkpost (Windows / config-file based) ──────────────────────────────

    def _run_rtkpost(
        self, rover, base, navs, output,
        base_lat, base_lon, base_alt, combined,
    ) -> bool:
        with tempfile.TemporaryDirectory() as tmpdir:
            conf_path = os.path.join(tmpdir, "ppk.conf")
            conf = RTKPOST_CONF_TEMPLATE.format(
                soltype="combined" if combined else "forward",
                base_lat=base_lat,
                base_lon=base_lon,
                base_alt=base_alt,
            )
            with open(conf_path, "w") as f:
                f.write(conf)

            cmd = [self.rtkpost_path, "-k", conf_path, "-o", output,
                   rover, base] + navs
            return self._execute(cmd, output)

    # ── shared execution ───────────────────────────────────────────────────

    def _execute(self, cmd: list[str], output_pos: str) -> bool:
        self.log(f"Ejecutando: {' '.join(cmd)}")
        try:
            result = subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                timeout=600,
            )
            for line in (result.stdout or "").splitlines():
                self.log(f"  {line}")
            for line in (result.stderr or "").splitlines():
                self.log(f"  {line}")

            if result.returncode != 0:
                self.log(f"ERROR: RTKLIB terminó con código {result.returncode}")
                return False

            if not Path(output_pos).exists():
                self.log("ERROR: no se generó el archivo .pos")
                return False

            lines = sum(1 for l in open(output_pos) if not l.startswith("%"))
            self.log(f"PPK completado: {output_pos}  ({lines} épocas)")
            return True

        except subprocess.TimeoutExpired:
            self.log("ERROR: RTKLIB tardó demasiado (>10 min)")
            return False
        except Exception as e:
            self.log(f"ERROR ejecutando RTKLIB: {e}")
            return False
