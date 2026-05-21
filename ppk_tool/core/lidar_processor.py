"""
LiDAR point cloud processor.
Applies PPK trajectory corrections to LAS/LAZ point cloud files.
"""

import numpy as np
from pathlib import Path
from typing import Callable
from dataclasses import dataclass

try:
    import laspy
    HAS_LASPY = True
except ImportError:
    HAS_LASPY = False

from .trajectory import Trajectory


@dataclass
class LidarStats:
    n_points: int
    x_min: float
    x_max: float
    y_min: float
    y_max: float
    z_min: float
    z_max: float
    has_rgb: bool
    has_intensity: bool
    has_gps_time: bool


def load_las(path: str | Path, log: Callable[[str], None] = print) -> "laspy.LasData":
    if not HAS_LASPY:
        raise RuntimeError("laspy no está instalado. Ejecuta: pip install laspy lazrs")
    path = Path(path)
    log(f"Cargando {path.name} ...")
    las = laspy.read(str(path))
    log(f"  {len(las.points):,} puntos cargados")
    return las


def get_stats(las: "laspy.LasData") -> LidarStats:
    x = las.x
    y = las.y
    z = las.z
    dims = [d.name for d in las.point_format.dimensions]
    return LidarStats(
        n_points=len(las.points),
        x_min=float(x.min()), x_max=float(x.max()),
        y_min=float(y.min()), y_max=float(y.max()),
        z_min=float(z.min()), z_max=float(z.max()),
        has_rgb="red" in dims,
        has_intensity="intensity" in dims,
        has_gps_time="gps_time" in dims,
    )


def apply_trajectory_correction(
    las: "laspy.LasData",
    trajectory: Trajectory,
    original_trajectory: Trajectory,
    log: Callable[[str], None] = print,
) -> "laspy.LasData":
    """
    Correct point cloud positions by applying the difference between
    the PPK trajectory and the original GNSS trajectory.

    Strategy: for each LiDAR point (via gps_time), compute the delta
    between PPK and original position, and shift the point accordingly.

    Requires:
      - las.gps_time populated (standard for L1/L2 output)
      - Both trajectories covering the same time range
    """
    dims = [d.name for d in las.point_format.dimensions]
    if "gps_time" not in dims:
        raise ValueError("La nube de puntos no tiene campo gps_time. No se puede aplicar corrección por tiempo.")

    gps_times = np.array(las.gps_time)
    log(f"Interpolando correcciones para {len(gps_times):,} tiempos ...")

    ppk_pos = trajectory.interpolate(gps_times)         # lat, lon, alt, ...
    orig_pos = original_trajectory.interpolate(gps_times)

    # Convert lat/lon delta to metric offsets (approximate, flat earth)
    R = 6378137.0
    lat_rad = np.radians(ppk_pos[:, 0])

    delta_lat = ppk_pos[:, 0] - orig_pos[:, 0]
    delta_lon = ppk_pos[:, 1] - orig_pos[:, 1]
    delta_alt = ppk_pos[:, 2] - orig_pos[:, 2]

    delta_n = np.radians(delta_lat) * R              # northing delta (m)
    delta_e = np.radians(delta_lon) * R * np.cos(lat_rad)  # easting delta (m)
    delta_u = delta_alt                              # up delta (m)

    log(f"Delta medio (N, E, U): {delta_n.mean():.4f}, {delta_e.mean():.4f}, {delta_u.mean():.4f} m")

    new_las = laspy.LasData(header=las.header, points=las.points.copy())
    new_las.x = las.x + delta_e
    new_las.y = las.y + delta_n
    new_las.z = las.z + delta_u

    log("Corrección aplicada a la nube de puntos.")
    return new_las


def save_las(las: "laspy.LasData", path: str | Path, log: Callable[[str], None] = print) -> None:
    path = Path(path)
    log(f"Guardando {path.name} ...")
    las.write(str(path))
    size_mb = path.stat().st_size / 1e6
    log(f"  Guardado: {path} ({size_mb:.1f} MB)")


def decimate_for_preview(las: "laspy.LasData", max_points: int = 200_000) -> np.ndarray:
    """Return Nx3 array of decimated XYZ for visualization."""
    n = len(las.points)
    if n <= max_points:
        step = 1
    else:
        step = n // max_points
    x = np.array(las.x[::step])
    y = np.array(las.y[::step])
    z = np.array(las.z[::step])
    return np.column_stack([x, y, z])
