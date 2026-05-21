"""
PPK processor: interfaces with RTKLIB rtkpost to compute
corrected trajectory from rover + base RINEX files.
"""

import os
import shutil
import subprocess
import tempfile
import platform
from pathlib import Path
from typing import Callable


RTKLIB_CONF_TEMPLATE = """\
pos1-posmode       =kinematic
pos1-frequency     =l1+l2
pos1-soltype       =forward
pos1-elmask        =15
pos1-snrmask_r     =off
pos1-snrmask_b     =off
pos1-dynamics      =off
pos1-tidecorr      =off
pos1-ionoopt       =brdc
pos1-tropopt       =saas
pos1-sateph        =brdc
pos1-posopt1       =off
pos1-posopt2       =off
pos1-posopt3       =off
pos1-posopt4       =off
pos1-posopt5       =off
pos1-exclsats      =
pos1-navsys        =63
pos2-armode        =continuous
pos2-gloarmode     =on
pos2-bdsarmode     =off
pos2-arthres       =3
pos2-arlockcnt     =0
pos2-arelmask      =0
pos2-arminfix      =10
pos2-armaxiter     =1
pos2-elmaskhold    =0
pos2-aroutcnt      =5
pos2-maxage        =30
pos2-syncsol       =off
pos2-slipthres     =0.05
pos2-rejionno      =30
pos2-rejgdop       =30
pos2-niter         =1
pos2-baselen       =0
pos2-basesig       =0
out-solformat      =llh
out-outhead        =on
out-outopt         =on
out-outvel         =off
out-timesys        =gpst
out-timeform       =hms
out-timendec       =3
out-degform        =deg
out-fieldsep       =
out-outsingle      =off
out-maxsolstd      =0
out-height         =ellipsoidal
out-geoid          =internal
out-solstatic      =all
out-nmeaintv1      =0
out-nmeaintv2      =0
out-rnxver         =2
misc-timeinterp    =on
misc-sbasatsel     =0
misc-rnxopt1       =
misc-rnxopt2       =
misc-pppopt        =
ant1-postype       =llh
ant1-pos1          =0
ant1-pos2          =0
ant1-pos3          =0
ant1-antdelu       =0
ant1-antdeln       =0
ant1-antdele       =0
ant2-postype       =llh
ant2-pos1          ={base_lat}
ant2-pos2          ={base_lon}
ant2-pos3          ={base_alt}
ant2-antdelu       =0
ant2-antdeln       =0
ant2-antdele       =0
"""


class PPKProcessor:
    def __init__(self, log_callback: Callable[[str], None] | None = None):
        self.log = log_callback or print
        self.rtkpost_path = self._find_rtkpost()

    def _find_rtkpost(self) -> str | None:
        names = ["rtkpost", "rtkpost.exe", "rnx2rtkp", "rnx2rtkp.exe"]
        for name in names:
            found = shutil.which(name)
            if found:
                return found

        common_paths = [
            "/usr/local/bin/rtkpost",
            "/usr/bin/rtkpost",
            "/opt/rtklib/bin/rtkpost",
            r"C:\RTKLIB\bin\rtkpost.exe",
            r"C:\Program Files\RTKLIB\rtkpost.exe",
        ]
        for p in common_paths:
            if Path(p).exists():
                return p
        return None

    @property
    def is_rtklib_available(self) -> bool:
        return self.rtkpost_path is not None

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
        Run RTKLIB rtkpost to generate PPK trajectory.

        Parameters
        ----------
        rover_obs    : Path to rover RINEX observation file
        base_obs     : Path to base station RINEX observation file
        nav_files    : List of navigation/ephemeris files (.nav, .hnav, .gnav, etc.)
        output_pos   : Path for output .pos file
        base_lat/lon/alt : Known base station coordinates (ITRF/WGS84). If 0,
                           RTKLIB will attempt to determine from RINEX header.
        """
        if not self.is_rtklib_available:
            self.log("ERROR: rtkpost no encontrado. Instala RTKLIB y asegúrate de que esté en el PATH.")
            return False

        with tempfile.TemporaryDirectory() as tmpdir:
            conf_path = os.path.join(tmpdir, "ppk.conf")
            conf_content = RTKLIB_CONF_TEMPLATE.format(
                base_lat=base_lat,
                base_lon=base_lon,
                base_alt=base_alt,
            )
            if use_combined_forward_backward:
                conf_content = conf_content.replace(
                    "pos1-soltype       =forward",
                    "pos1-soltype       =combined",
                )

            with open(conf_path, "w") as f:
                f.write(conf_content)

            cmd = [self.rtkpost_path, "-k", conf_path, "-o", output_pos,
                   rover_obs, base_obs] + nav_files

            self.log(f"Ejecutando: {' '.join(cmd)}")

            try:
                result = subprocess.run(
                    cmd,
                    capture_output=True,
                    text=True,
                    timeout=600,
                )
                if result.stdout:
                    for line in result.stdout.splitlines():
                        self.log(line)
                if result.stderr:
                    for line in result.stderr.splitlines():
                        self.log(f"  {line}")

                if result.returncode != 0:
                    self.log(f"ERROR: rtkpost terminó con código {result.returncode}")
                    return False

                if not Path(output_pos).exists():
                    self.log("ERROR: No se generó el archivo .pos")
                    return False

                self.log(f"PPK completado: {output_pos}")
                return True

            except subprocess.TimeoutExpired:
                self.log("ERROR: rtkpost tardó demasiado (>10 min)")
                return False
            except Exception as e:
                self.log(f"ERROR ejecutando rtkpost: {e}")
                return False
