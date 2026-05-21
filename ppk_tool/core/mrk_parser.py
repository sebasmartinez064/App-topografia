"""
Parser for DJI Zenmuse L1/L2 MRK (mark) files.
MRK files contain camera trigger timestamps and initial GNSS positions.

Supported formats:
  - DJI L1 MRK v1: space-separated, GPS week + ToW
  - DJI L1/L2 MRK v2: includes UTC date string
  - DJI P1/L2 combined format
"""

import re
import numpy as np
from dataclasses import dataclass, field
from pathlib import Path
from datetime import datetime, timezone, timedelta


GPS_EPOCH = datetime(1980, 1, 6, tzinfo=timezone.utc)
GPS_LEAP_SECONDS = 18  # as of 2024


@dataclass
class MrkRecord:
    image_index: int
    gps_time: float          # continuous GPS seconds since epoch
    timestamp_utc: datetime
    lat: float               # degrees
    lon: float               # degrees
    alt: float               # ellipsoidal height, meters
    fix_type: int            # 1=fix, 2=float, 3=single
    std_n: float             # m
    std_e: float             # m
    std_d: float             # m
    image_name: str = ""


def gps_week_tow_to_utc(week: int, tow: float) -> datetime:
    gps_sec = GPS_EPOCH + timedelta(weeks=week, seconds=tow)
    utc = gps_sec - timedelta(seconds=GPS_LEAP_SECONDS)
    return utc


def gps_week_tow_to_continuous(week: int, tow: float) -> float:
    return week * 7 * 86400.0 + tow


def parse_mrk_file(path: str | Path) -> list[MrkRecord]:
    path = Path(path)
    text = path.read_text(errors="replace")
    records = []

    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("%") or line.startswith("#"):
            continue
        rec = _try_parse_line(line)
        if rec is not None:
            records.append(rec)

    records.sort(key=lambda r: r.gps_time)
    return records


def _try_parse_line(line: str) -> MrkRecord | None:
    # Try format: index GPS_week GPS_ToW lat lon alt fix std_n std_e std_d
    # Example: 1 2286 432827.050 22.693400 114.051700 100.456 1 0.012 0.015 0.008
    tokens = line.split()
    if len(tokens) < 9:
        return None

    try:
        idx = int(tokens[0])
        # Discriminate between week-based and UTC-date-based formats
        if len(tokens) >= 10 and re.match(r"^\d{4}/\d{2}/\d{2}$", tokens[2]):
            return _parse_utc_format(tokens)
        else:
            return _parse_week_format(tokens)
    except (ValueError, IndexError):
        return None


def _parse_week_format(tokens: list[str]) -> MrkRecord | None:
    """Format: index week tow lat lon alt fix std_n std_e std_d [name]"""
    try:
        idx = int(tokens[0])
        week = int(tokens[1])
        tow = float(tokens[2])
        lat = float(tokens[3])
        lon = float(tokens[4])
        alt = float(tokens[5])
        fix = int(float(tokens[6]))
        std_n = float(tokens[7])
        std_e = float(tokens[8])
        std_d = float(tokens[9]) if len(tokens) > 9 else 0.0
        name = tokens[10] if len(tokens) > 10 else f"IMG_{idx:04d}"
        utc = gps_week_tow_to_utc(week, tow)
        gps_cont = gps_week_tow_to_continuous(week, tow)
        return MrkRecord(idx, gps_cont, utc, lat, lon, alt, fix, std_n, std_e, std_d, name)
    except (ValueError, IndexError):
        return None


def _parse_utc_format(tokens: list[str]) -> MrkRecord | None:
    """Format: index tow YYYY/MM/DD HH:MM:SS.ffffff lat lon alt fix std_n std_e std_d"""
    try:
        idx = int(tokens[0])
        tow = float(tokens[1])
        date_str = tokens[2]
        time_str = tokens[3]
        dt_str = f"{date_str} {time_str}"
        try:
            utc = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S.%f").replace(tzinfo=timezone.utc)
        except ValueError:
            utc = datetime.strptime(dt_str, "%Y/%m/%d %H:%M:%S").replace(tzinfo=timezone.utc)

        offset = 4
        lat = float(tokens[offset])
        lon = float(tokens[offset + 1])
        alt = float(tokens[offset + 2])
        fix = int(float(tokens[offset + 3]))
        std_n = float(tokens[offset + 4])
        std_e = float(tokens[offset + 5])
        std_d = float(tokens[offset + 6]) if len(tokens) > offset + 6 else 0.0
        name = tokens[offset + 7] if len(tokens) > offset + 7 else f"IMG_{idx:04d}"

        gps_delta = (utc - GPS_EPOCH).total_seconds() + GPS_LEAP_SECONDS
        return MrkRecord(idx, gps_delta, utc, lat, lon, alt, fix, std_n, std_e, std_d, name)
    except (ValueError, IndexError):
        return None


def mrk_to_array(records: list[MrkRecord]) -> np.ndarray:
    """Return Nx7 array: [gps_time, lat, lon, alt, std_n, std_e, std_d]"""
    return np.array([[r.gps_time, r.lat, r.lon, r.alt, r.std_n, r.std_e, r.std_d]
                     for r in records])
