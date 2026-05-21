"""
Export corrected camera positions to various formats:
  - Metashape reference CSV
  - Metashape Python automation script
  - EXIF update (PIL-based)
"""

import csv
import json
import math
from pathlib import Path
from typing import Callable

import numpy as np

from .mrk_parser import MrkRecord
from .trajectory import Trajectory


METASHAPE_CSV_HEADER = [
    "Label", "Longitude", "Latitude", "Altitude",
    "Yaw", "Pitch", "Roll",
    "Accuracy_horz", "Accuracy_vert",
    "Fix_Type"
]


def export_metashape_csv(
    mrk_records: list[MrkRecord],
    trajectory: Trajectory,
    output_path: str | Path,
    log: Callable[[str], None] = print,
) -> None:
    """
    Generate Metashape-compatible reference CSV with PPK-corrected positions.
    Columns: Label, Longitude, Latitude, Altitude, Yaw, Pitch, Roll, Acc_h, Acc_v
    """
    output_path = Path(output_path)
    times = np.array([r.gps_time for r in mrk_records])
    corrected = trajectory.interpolate(times)

    with open(output_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(METASHAPE_CSV_HEADER)
        for i, rec in enumerate(mrk_records):
            lat, lon, alt = corrected[i, 0], corrected[i, 1], corrected[i, 2]
            std_n, std_e, std_u = corrected[i, 3], corrected[i, 4], corrected[i, 5]
            quality = int(corrected[i, 6])
            acc_h = math.sqrt(std_n**2 + std_e**2)
            acc_v = std_u
            label = rec.image_name if rec.image_name else f"IMG_{rec.image_index:04d}"
            writer.writerow([
                label,
                f"{lon:.10f}", f"{lat:.10f}", f"{alt:.4f}",
                "", "", "",   # Yaw/Pitch/Roll: filled from IMU if available
                f"{acc_h:.4f}", f"{acc_v:.4f}",
                quality,
            ])

    log(f"CSV Metashape exportado: {output_path} ({len(mrk_records)} imágenes)")


def export_metashape_script(
    csv_path: str | Path,
    images_folder: str | Path,
    output_path: str | Path,
    epsg: int = 4326,
    log: Callable[[str], None] = print,
) -> None:
    """
    Generate a Python script that automates processing in Agisoft Metashape.
    The user runs this script from Metashape's Tools > Run Script menu.
    """
    csv_path = Path(csv_path)
    images_folder = Path(images_folder)
    output_path = Path(output_path)

    script = f'''#!/usr/bin/env python3
"""
Script de automatización para Agisoft Metashape.
Cargado desde: Tools > Run Script (Ctrl+Shift+R)

Flujo:
  1. Crea un nuevo documento
  2. Agrega las imágenes del vuelo LiDAR
  3. Importa las posiciones PPK corregidas
  4. Alinea cámaras (alto detalle)
  5. Construye nube densa
  6. Construye DEM y ortofoto
"""

import Metashape
import os

# ── Configuración ──────────────────────────────────────────────────────────────
IMAGES_FOLDER = r"{images_folder}"
PPK_CSV       = r"{csv_path}"
OUTPUT_DIR    = r"{output_path.parent}"
PROJECT_NAME  = "vuelo_lidar_ppk"
EPSG          = {epsg}   # Sistema de referencia de salida

# ── Inicializar ────────────────────────────────────────────────────────────────
doc = Metashape.app.document
doc.clear()

chunk = doc.addChunk()
chunk.label = "Vuelo LiDAR PPK"

# ── Agregar imágenes ───────────────────────────────────────────────────────────
image_exts = {{".jpg", ".jpeg", ".tif", ".tiff", ".png"}}
images = [
    os.path.join(IMAGES_FOLDER, f)
    for f in os.listdir(IMAGES_FOLDER)
    if os.path.splitext(f)[1].lower() in image_exts
]
images.sort()
chunk.addPhotos(images)
print(f"Imágenes cargadas: {{len(images)}}")

# ── Importar posiciones PPK ────────────────────────────────────────────────────
crs = Metashape.CoordinateSystem(f"EPSG::{EPSG}")
chunk.importReference(
    PPK_CSV,
    format=Metashape.ReferenceFormatCSV,
    columns="nxyzcYPRab",   # Label, Lon, Lat, Alt, _, Yaw, Pitch, Roll, Acc_h, Acc_v
    delimiter=",",
    crs=crs,
    skip_rows=1,
)
chunk.updateTransform()
print("Posiciones PPK importadas.")

# ── Alinear cámaras ───────────────────────────────────────────────────────────
chunk.matchPhotos(
    accuracy=Metashape.HighAccuracy,
    generic_preselection=True,
    reference_preselection=True,
)
chunk.alignCameras()
print(f"Cámaras alineadas: {{sum(c.transform is not None for c in chunk.cameras)}}/{{len(chunk.cameras)}}")

# ── Optimizar con posiciones PPK ───────────────────────────────────────────────
chunk.optimizeCameras(
    fit_f=True, fit_cx=True, fit_cy=True,
    fit_b1=True, fit_b2=True,
    fit_k1=True, fit_k2=True, fit_k3=True,
)

# ── Nube densa ────────────────────────────────────────────────────────────────
chunk.buildDepthMaps(quality=Metashape.HighQuality, filter_mode=Metashape.MildFiltering)
chunk.buildPointCloud()
print("Nube densa construida.")

# ── DEM ───────────────────────────────────────────────────────────────────────
out_crs = Metashape.CoordinateSystem(f"EPSG::{EPSG}")
chunk.buildDem(source_data=Metashape.PointCloudData, interpolation=Metashape.EnabledInterpolation)
chunk.exportRaster(
    os.path.join(OUTPUT_DIR, PROJECT_NAME + "_dem.tif"),
    source_data=Metashape.ElevationData,
    image_format=Metashape.ImageFormatTIFF,
    crs=out_crs,
)

# ── Ortofoto ──────────────────────────────────────────────────────────────────
chunk.buildOrthomosaic(surface_data=Metashape.ElevationData, blending_mode=Metashape.MosaicBlending)
chunk.exportRaster(
    os.path.join(OUTPUT_DIR, PROJECT_NAME + "_ortho.tif"),
    source_data=Metashape.OrthomosaicData,
    image_format=Metashape.ImageFormatTIFF,
    crs=out_crs,
)

# ── Guardar proyecto ──────────────────────────────────────────────────────────
doc.save(os.path.join(OUTPUT_DIR, PROJECT_NAME + ".psx"))
print("\\n✓ Procesamiento completado.")
print(f"  DEM:      {{PROJECT_NAME}}_dem.tif")
print(f"  Ortofoto: {{PROJECT_NAME}}_ortho.tif")
print(f"  Proyecto: {{PROJECT_NAME}}.psx")
'''

    with open(output_path, "w", encoding="utf-8") as f:
        f.write(script)

    log(f"Script Metashape exportado: {output_path}")


def export_summary_json(
    mrk_records: list[MrkRecord],
    trajectory: Trajectory,
    output_path: str | Path,
) -> None:
    times = np.array([r.gps_time for r in mrk_records])
    corrected = trajectory.interpolate(times)

    t_start, t_end = trajectory.time_range
    summary = {
        "ppk_trajectory": {
            "n_points": trajectory.n_points,
            "fix_ratio_pct": round(trajectory.fix_ratio * 100, 1),
            "time_start": t_start,
            "time_end": t_end,
        },
        "images": {
            "count": len(mrk_records),
            "with_fix": int(np.sum(corrected[:, 6] == 1)),
            "with_float": int(np.sum(corrected[:, 6] == 2)),
            "mean_h_accuracy_m": float(np.sqrt(corrected[:, 3]**2 + corrected[:, 4]**2).mean()),
            "mean_v_accuracy_m": float(corrected[:, 5].mean()),
        },
    }

    with open(output_path, "w") as f:
        json.dump(summary, f, indent=2)
