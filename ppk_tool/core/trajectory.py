"""
Parse RTKLIB .pos output files and interpolate corrected positions
at arbitrary timestamps (e.g. camera trigger times from MRK files).
"""

import re
import numpy as np
from dataclasses import dataclass
from datetime import datetime, timezone, timedelta
from pathlib import Path
from scipy.interpolate import interp1d


GPS_EPOCH = datetime(1980, 1, 6, tzinfo=timezone.utc)
GPS_LEAP_SECONDS = 18


@dataclass
class PosRecord:
    gps_time: float      # continuous GPS seconds since epoch
    timestamp_utc: datetime
    lat: float           # degrees
    lon: float           # degrees
    alt: float           # ellipsoidal height, meters
    quality: int         # 1=fix, 2=float, 4=DGPS, 5=single
    n_sats: int
    std_n: float         # m
    std_e: float         # m
    std_u: float         # m


class Trajectory:
    def __init__(self, records: list[PosRecord]):
        self.records = records
        arr = np.array([[r.gps_time, r.lat, r.lon, r.alt, r.quality,
                         r.std_n, r.std_e, r.std_u] for r in records])
        self._t = arr[:, 0]
        self._lat = arr[:, 1]
        self._lon = arr[:, 2]
        self._alt = arr[:, 3]
        self._quality = arr[:, 4]
        self._std_n = arr[:, 5]
        self._std_e = arr[:, 6]
        self._std_u = arr[:, 7]

        kind = "linear"
        self._f_lat = interp1d(self._t, self._lat, kind=kind, bounds_error=False, fill_value="extrapolate")
        self._f_lon = interp1d(self._t, self._lon, kind=kind, bounds_error=False, fill_value="extrapolate")
        self._f_alt = interp1d(self._t, self._alt, kind=kind, bounds_error=False, fill_value="extrapolate")
        self._f_std_n = interp1d(self._t, self._std_n, kind=kind, bounds_error=False, fill_value="extrapolate")
        self._f_std_e = interp1d(self._t, self._std_e, kind=kind, bounds_error=False, fill_value="extrapolate")
        self._f_std_u = interp1d(self._t, self._std_u, kind=kind, bounds_error=False, fill_value="extrapolate")

    @property
    def time_range(self) -> tuple[float, float]:
        return float(self._t[0]), float(self._t[-1])

    @property
    def n_points(self) -> int:
        return len(self.records)

    @property
    def fix_ratio(self) -> float:
        n_fix = np.sum(self._quality == 1)
        return n_fix / max(len(self._quality), 1)

    def interpolate(self, gps_times: np.ndarray) -> np.ndarray:
        """
        Interpolate trajectory at given GPS times.
        Returns Nx7 array: [lat, lon, alt, std_n, std_e, std_u, nearest_quality].
        """
        lat = self._f_lat(gps_times)
        lon = self._f_lon(gps_times)
        alt = self._f_alt(gps_times)
        std_n = self._f_std_n(gps_times)
        std_e = self._f_std_e(gps_times)
        std_u = self._f_std_u(gps_times)

        quality = np.interp(gps_times, self._t, self._quality).round().astype(int)

        return np.column_stack([lat, lon, alt, std_n, std_e, std_u, quality])


def _gpst_to_continuous(date_str: str, time_str: str) -> float:
    """Convert RTKLIB GPST date/time string to continuous GPS seconds."""
    dt_str = f"{date_str} {time_str}"
    try:
        dt = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S.%f").replace(tzinfo=timezone.utc)
    except ValueError:
        dt = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S").replace(tzinfo=timezone.utc)
    # GPST = UTC + leap_seconds
    gpst = dt + timedelta(seconds=GPS_LEAP_SECONDS)
    return (gpst - GPS_EPOCH).total_seconds()


def parse_pos_file(path: str | Path) -> Trajectory:
    """Parse RTKLIB .pos solution file and return a Trajectory."""
    path = Path(path)
    records: list[PosRecord] = []

    with open(path, "r", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("%") or line.startswith("#"):
                continue
            rec = _parse_pos_line(line)
            if rec is not None:
                records.append(rec)

    if not records:
        raise ValueError(f"No valid records found in {path}")

    records.sort(key=lambda r: r.gps_time)
    return Trajectory(records)


def _parse_pos_line(line: str) -> PosRecord | None:
    """
    RTKLIB pos line format:
    date time lat(deg) lon(deg) height(m) Q ns sdn(m) sde(m) sdu(m) sdne sdeu sdun age ratio
    """
    tokens = line.split()
    if len(tokens) < 10:
        return None
    try:
        date_str = tokens[0]
        time_str = tokens[1]
        lat = float(tokens[2])
        lon = float(tokens[3])
        alt = float(tokens[4])
        quality = int(tokens[5])
        n_sats = int(tokens[6])
        std_n = float(tokens[7])
        std_e = float(tokens[8])
        std_u = float(tokens[9])

        gps_t = _gpst_to_continuous(date_str, time_str)
        dt_str = f"{date_str} {time_str}"
        try:
            utc = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S.%f").replace(tzinfo=timezone.utc)
        except ValueError:
            utc = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S").replace(tzinfo=timezone.utc)

        return PosRecord(gps_t, utc, lat, lon, alt, quality, n_sats, std_n, std_e, std_u)
    except (ValueError, IndexError):
        return None
