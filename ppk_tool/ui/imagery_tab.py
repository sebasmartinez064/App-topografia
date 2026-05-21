"""
Imagery georeferencing tab.
Parses DJI MRK files, applies PPK trajectory, exports Metashape CSV.
"""

import os
from pathlib import Path
from PyQt6.QtWidgets import (
    QWidget, QVBoxLayout, QHBoxLayout, QGroupBox, QLabel,
    QLineEdit, QPushButton, QFileDialog, QTableWidget,
    QTableWidgetItem, QHeaderView, QMessageBox, QSpinBox,
    QComboBox, QSplitter, QFrame,
)
from PyQt6.QtCore import Qt, QThread, pyqtSignal
from PyQt6.QtGui import QColor, QBrush

from core.mrk_parser import parse_mrk_file, MrkRecord
from core.trajectory import Trajectory
from core.exporters import export_metashape_csv, export_metashape_script, export_summary_json

import numpy as np


FIX_COLORS = {1: "#4ec9b0", 2: "#dcdcaa", 3: "#ce9178", 4: "#9cdcfe", 5: "#d4d4d4"}
FIX_LABELS = {1: "Fix", 2: "Float", 3: "SBAS", 4: "DGPS", 5: "Single"}


class ImageryTab(QWidget):
    def __init__(self, log_fn, parent=None):
        super().__init__(parent)
        self._log = log_fn
        self._mrk_records: list[MrkRecord] = []
        self._trajectory: Trajectory | None = None
        self._build_ui()

    def set_trajectory(self, traj: Trajectory):
        self._trajectory = traj
        self._log(f"OK Trayectoria PPK recibida ({traj.n_points} pts, fix={traj.fix_ratio*100:.1f}%)")
        self._update_table()
        self._export_btn.setEnabled(True)
        self._metashape_btn.setEnabled(True)

    def _build_ui(self):
        root = QVBoxLayout(self)
        root.setSpacing(10)

        # ── Archivo MRK ────────────────────────────────────────────────────
        mrk_box = QGroupBox("Archivo MRK (DJI Zenmuse L1/L2)")
        mrk_layout = QVBoxLayout(mrk_box)

        mrk_row = QHBoxLayout()
        mrk_lbl = QLabel("Archivo .MRK:")
        mrk_lbl.setMinimumWidth(110)
        self._mrk_edit = QLineEdit()
        self._mrk_edit.setPlaceholderText("T_XXXXX.MRK  —  archivo de tiempos de disparo de cámara")
        mrk_btn = QPushButton("Buscar")
        mrk_btn.setMaximumWidth(70)
        mrk_btn.clicked.connect(self._browse_mrk)
        mrk_row.addWidget(mrk_lbl)
        mrk_row.addWidget(self._mrk_edit)
        mrk_row.addWidget(mrk_btn)
        mrk_layout.addLayout(mrk_row)

        load_btn = QPushButton("Cargar MRK")
        load_btn.clicked.connect(self._load_mrk)
        mrk_layout.addWidget(load_btn)
        root.addWidget(mrk_box)

        # ── Tabla de imágenes ──────────────────────────────────────────────
        table_box = QGroupBox("Imágenes y posiciones corregidas")
        table_layout = QVBoxLayout(table_box)
        self._table = QTableWidget(0, 8)
        self._table.setHorizontalHeaderLabels([
            "#", "Imagen", "Lat PPK (°)", "Lon PPK (°)", "Alt PPK (m)",
            "Acc H (m)", "Acc V (m)", "Fix"
        ])
        self._table.horizontalHeader().setSectionResizeMode(QHeaderView.ResizeMode.Stretch)
        self._table.setAlternatingRowColors(True)
        self._table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
        self._table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)
        table_layout.addWidget(self._table)
        root.addWidget(table_box, stretch=1)

        # ── Exportar ───────────────────────────────────────────────────────
        export_box = QGroupBox("Exportar")
        export_layout = QVBoxLayout(export_box)

        csv_row = QHBoxLayout()
        self._csv_edit = QLineEdit()
        self._csv_edit.setPlaceholderText("posiciones_ppk.csv")
        csv_browse = QPushButton("…")
        csv_browse.setMaximumWidth(30)
        csv_browse.clicked.connect(self._browse_csv_out)
        self._export_btn = QPushButton("Exportar CSV Metashape")
        self._export_btn.setEnabled(False)
        self._export_btn.setStyleSheet("""
            QPushButton { background: #0e639c; color: white; border-radius:4px; padding:4px 10px; }
            QPushButton:hover { background: #1177bb; }
            QPushButton:disabled { background: #555; color: #999; }
        """)
        self._export_btn.clicked.connect(self._export_csv)
        csv_row.addWidget(QLabel("Salida CSV:"))
        csv_row.addWidget(self._csv_edit)
        csv_row.addWidget(csv_browse)
        csv_row.addWidget(self._export_btn)
        export_layout.addLayout(csv_row)

        ms_row = QHBoxLayout()
        self._images_edit = QLineEdit()
        self._images_edit.setPlaceholderText("Carpeta con imágenes del vuelo")
        img_browse = QPushButton("…")
        img_browse.setMaximumWidth(30)
        img_browse.clicked.connect(self._browse_images_folder)
        self._epsg_spin = QSpinBox()
        self._epsg_spin.setRange(1024, 99999)
        self._epsg_spin.setValue(4326)
        self._epsg_spin.setPrefix("EPSG: ")
        self._epsg_spin.setMinimumWidth(110)
        self._metashape_btn = QPushButton("Generar script Metashape")
        self._metashape_btn.setEnabled(False)
        self._metashape_btn.setStyleSheet("""
            QPushButton { background: #3c873a; color: white; border-radius:4px; padding:4px 10px; }
            QPushButton:hover { background: #4caf50; }
            QPushButton:disabled { background: #555; color: #999; }
        """)
        self._metashape_btn.clicked.connect(self._export_metashape_script)
        ms_row.addWidget(QLabel("Imágenes:"))
        ms_row.addWidget(self._images_edit)
        ms_row.addWidget(img_browse)
        ms_row.addWidget(QLabel("CRS salida:"))
        ms_row.addWidget(self._epsg_spin)
        ms_row.addWidget(self._metashape_btn)
        export_layout.addLayout(ms_row)
        root.addWidget(export_box)

    # ── Actions ────────────────────────────────────────────────────────────

    def _browse_mrk(self):
        path, _ = QFileDialog.getOpenFileName(
            self, "Seleccionar MRK", "", "MRK (*.mrk *.MRK);;Todos (*.*)"
        )
        if path:
            self._mrk_edit.setText(path)

    def _load_mrk(self):
        path = self._mrk_edit.text().strip()
        if not path:
            QMessageBox.warning(self, "Sin archivo", "Selecciona un archivo .MRK primero.")
            return
        try:
            self._mrk_records = parse_mrk_file(path)
            self._log(f"OK MRK cargado: {len(self._mrk_records)} imágenes")
            self._update_table()
        except Exception as e:
            self._log(f"ERROR al cargar MRK: {e}")
            QMessageBox.critical(self, "Error MRK", str(e))

    def _update_table(self):
        if not self._mrk_records:
            return

        corrected = None
        if self._trajectory is not None:
            import numpy as np
            times = np.array([r.gps_time for r in self._mrk_records])
            corrected = self._trajectory.interpolate(times)

        self._table.setRowCount(len(self._mrk_records))
        for i, rec in enumerate(self._mrk_records):
            vals = [str(rec.image_index), rec.image_name or f"IMG_{rec.image_index:04d}"]

            if corrected is not None:
                lat, lon, alt = corrected[i, 0], corrected[i, 1], corrected[i, 2]
                std_n, std_e, std_u = corrected[i, 3], corrected[i, 4], corrected[i, 5]
                quality = int(corrected[i, 6])
                import math
                acc_h = math.sqrt(std_n**2 + std_e**2)
                vals += [f"{lat:.8f}", f"{lon:.8f}", f"{alt:.3f}",
                         f"{acc_h:.4f}", f"{std_u:.4f}",
                         FIX_LABELS.get(quality, str(quality))]
                fix_color = FIX_COLORS.get(quality, "#d4d4d4")
            else:
                vals += [f"{rec.lat:.8f}", f"{rec.lon:.8f}", f"{rec.alt:.3f}",
                         f"{rec.std_n:.4f}", f"{rec.std_d:.4f}",
                         FIX_LABELS.get(rec.fix_type, str(rec.fix_type))]
                fix_color = FIX_COLORS.get(rec.fix_type, "#d4d4d4")

            for j, v in enumerate(vals):
                item = QTableWidgetItem(v)
                item.setTextAlignment(Qt.AlignmentFlag.AlignCenter)
                if j == 7:  # Fix column
                    item.setForeground(QBrush(QColor(fix_color)))
                self._table.setItem(i, j, item)

    def _browse_csv_out(self):
        path, _ = QFileDialog.getSaveFileName(
            self, "Guardar CSV", "posiciones_ppk.csv", "CSV (*.csv);;Todos (*.*)"
        )
        if path:
            self._csv_edit.setText(path)

    def _browse_images_folder(self):
        folder = QFileDialog.getExistingDirectory(self, "Carpeta de imágenes")
        if folder:
            self._images_edit.setText(folder)

    def _export_csv(self):
        if not self._mrk_records or self._trajectory is None:
            QMessageBox.warning(self, "Faltan datos", "Carga MRK y completa PPK primero.")
            return
        out = self._csv_edit.text().strip() or "posiciones_ppk.csv"
        try:
            export_metashape_csv(self._mrk_records, self._trajectory, out, self._log)
            self._log(f"OK CSV exportado: {out}")
        except Exception as e:
            self._log(f"ERROR exportando CSV: {e}")
            QMessageBox.critical(self, "Error", str(e))

    def _export_metashape_script(self):
        if not self._mrk_records or self._trajectory is None:
            QMessageBox.warning(self, "Faltan datos", "Completa el flujo PPK primero.")
            return
        csv_out = self._csv_edit.text().strip() or "posiciones_ppk.csv"
        images_folder = self._images_edit.text().strip() or "."
        script_path, _ = QFileDialog.getSaveFileName(
            self, "Guardar script Metashape", "metashape_ppk.py", "Python (*.py)"
        )
        if not script_path:
            return
        try:
            if not Path(csv_out).exists():
                export_metashape_csv(self._mrk_records, self._trajectory, csv_out, self._log)
            export_metashape_script(
                csv_out, images_folder, script_path,
                epsg=self._epsg_spin.value(), log=self._log
            )
            self._log(f"OK Script Metashape: {script_path}")
            self._log("  -> Abre Metashape → Tools → Run Script → selecciona el .py")
        except Exception as e:
            self._log(f"ERROR: {e}")
            QMessageBox.critical(self, "Error", str(e))
