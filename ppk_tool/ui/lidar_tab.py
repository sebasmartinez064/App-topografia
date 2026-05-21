"""
LiDAR processing tab: apply PPK trajectory corrections to LAS/LAZ point cloud.
"""

import os
from pathlib import Path
from PyQt6.QtWidgets import (
    QWidget, QVBoxLayout, QHBoxLayout, QGroupBox, QLabel,
    QLineEdit, QPushButton, QFileDialog, QProgressBar,
    QMessageBox, QTextEdit, QSplitter, QCheckBox,
)
from PyQt6.QtCore import Qt, QThread, pyqtSignal
from PyQt6.QtGui import QFont

try:
    import numpy as np
    from matplotlib.figure import Figure
    from matplotlib.backends.backend_qtagg import FigureCanvasQTAgg as FigureCanvas
    HAS_MPL = True
except ImportError:
    HAS_MPL = False

from core.trajectory import Trajectory, parse_pos_file


class LidarWorker(QThread):
    log_signal = pyqtSignal(str)
    finished = pyqtSignal(bool)

    def __init__(self, input_path, output_path, ppk_traj, orig_traj):
        super().__init__()
        self._input = input_path
        self._output = output_path
        self._ppk = ppk_traj
        self._orig = orig_traj

    def run(self):
        try:
            from core.lidar_processor import load_las, apply_trajectory_correction, save_las
            las = load_las(self._input, log=lambda m: self.log_signal.emit(m))
            corrected = apply_trajectory_correction(
                las, self._ppk, self._orig,
                log=lambda m: self.log_signal.emit(m)
            )
            save_las(corrected, self._output, log=lambda m: self.log_signal.emit(m))
            self.finished.emit(True)
        except Exception as e:
            self.log_signal.emit(f"ERROR: {e}")
            self.finished.emit(False)


class LidarTab(QWidget):
    def __init__(self, log_fn, parent=None):
        super().__init__(parent)
        self._log = log_fn
        self._ppk_traj: Trajectory | None = None
        self._orig_traj: Trajectory | None = None
        self._worker = None
        self._build_ui()

    def set_ppk_trajectory(self, traj: Trajectory):
        self._ppk_traj = traj
        self._ppk_status.setText(f"PPK: {traj.n_points} puntos, fix={traj.fix_ratio*100:.1f}%")
        self._ppk_status.setStyleSheet("color: #4ec9b0;")
        self._check_ready()

    def _build_ui(self):
        root = QVBoxLayout(self)
        root.setSpacing(10)

        # ── Estado trayectorias ────────────────────────────────────────────
        traj_box = QGroupBox("Trayectorias")
        traj_layout = QVBoxLayout(traj_box)

        self._ppk_status = QLabel("PPK: no cargada — completa el paso PPK primero")
        self._ppk_status.setStyleSheet("color: #ce9178;")
        traj_layout.addWidget(self._ppk_status)

        orig_row = QHBoxLayout()
        orig_lbl = QLabel("Trayectoria original (.pos o RINEX):")
        orig_lbl.setMinimumWidth(240)
        self._orig_edit = QLineEdit()
        self._orig_edit.setPlaceholderText(
            "Opcional: trayectoria GNSS original del drone (single point) para calcular delta"
        )
        orig_btn = QPushButton("Buscar")
        orig_btn.setMaximumWidth(70)
        orig_btn.clicked.connect(self._browse_orig)
        orig_row.addWidget(orig_lbl)
        orig_row.addWidget(self._orig_edit)
        orig_row.addWidget(orig_btn)
        traj_layout.addLayout(orig_row)

        load_orig_btn = QPushButton("Cargar trayectoria original")
        load_orig_btn.clicked.connect(self._load_orig_traj)
        traj_layout.addWidget(load_orig_btn)
        root.addWidget(traj_box)

        # ── Archivos LAS ───────────────────────────────────────────────────
        las_box = QGroupBox("Nube de puntos LiDAR (LAS/LAZ)")
        las_layout = QVBoxLayout(las_box)

        in_row = QHBoxLayout()
        in_lbl = QLabel("Entrada LAS/LAZ:")
        in_lbl.setMinimumWidth(140)
        self._las_in = QLineEdit()
        self._las_in.setPlaceholderText("nube_original.las / .laz")
        in_btn = QPushButton("Buscar")
        in_btn.setMaximumWidth(70)
        in_btn.clicked.connect(self._browse_las_in)
        in_row.addWidget(in_lbl)
        in_row.addWidget(self._las_in)
        in_row.addWidget(in_btn)
        las_layout.addLayout(in_row)

        out_row = QHBoxLayout()
        out_lbl = QLabel("Salida LAS:")
        out_lbl.setMinimumWidth(140)
        self._las_out = QLineEdit()
        self._las_out.setPlaceholderText("nube_corregida_ppk.las")
        out_btn = QPushButton("Buscar")
        out_btn.setMaximumWidth(70)
        out_btn.clicked.connect(self._browse_las_out)
        out_row.addWidget(out_lbl)
        out_row.addWidget(self._las_out)
        out_row.addWidget(out_btn)
        las_layout.addLayout(out_row)

        # Stats
        self._stats_lbl = QLabel("Estadísticas: (carga un archivo LAS para ver)")
        self._stats_lbl.setStyleSheet("font-family: Consolas,monospace; color: #9cdcfe;")
        las_layout.addWidget(self._stats_lbl)
        root.addWidget(las_box)

        # ── Visualización ──────────────────────────────────────────────────
        if HAS_MPL:
            viewer_box = QGroupBox("Vista previa nube de puntos (muestreo)")
            viewer_layout = QVBoxLayout(viewer_box)
            self._figure = Figure(figsize=(5, 3), facecolor="#1e1e1e")
            self._canvas = FigureCanvas(self._figure)
            self._canvas.setMinimumHeight(200)
            viewer_layout.addWidget(self._canvas)
            preview_btn = QPushButton("Vista previa")
            preview_btn.clicked.connect(self._show_preview)
            viewer_layout.addWidget(preview_btn)
            root.addWidget(viewer_box)

        # ── Botón procesar ─────────────────────────────────────────────────
        self._process_btn = QPushButton("Aplicar corrección PPK a nube de puntos")
        self._process_btn.setEnabled(False)
        self._process_btn.setMinimumHeight(40)
        self._process_btn.setStyleSheet("""
            QPushButton { background:#0e639c; color:white; font-weight:bold; border-radius:4px; }
            QPushButton:hover { background:#1177bb; }
            QPushButton:disabled { background:#555; color:#999; }
        """)
        self._process_btn.clicked.connect(self._process)
        root.addWidget(self._process_btn)

        self._progress = QProgressBar()
        self._progress.setRange(0, 0)
        self._progress.setVisible(False)
        root.addWidget(self._progress)

        root.addStretch()

    # ── Helpers ────────────────────────────────────────────────────────────

    def _check_ready(self):
        self._process_btn.setEnabled(
            self._ppk_traj is not None and
            self._orig_traj is not None and
            bool(self._las_in.text().strip()) and
            bool(self._las_out.text().strip())
        )

    def _browse_orig(self):
        path, _ = QFileDialog.getOpenFileName(
            self, "Trayectoria original", "",
            "Solución RTKLIB (*.pos);;Todos (*.*)"
        )
        if path:
            self._orig_edit.setText(path)

    def _load_orig_traj(self):
        path = self._orig_edit.text().strip()
        if not path:
            QMessageBox.warning(self, "Sin archivo", "Selecciona el archivo de trayectoria original.")
            return
        try:
            self._orig_traj = parse_pos_file(path)
            self._log(f"OK Trayectoria original: {self._orig_traj.n_points} puntos")
            self._check_ready()
        except Exception as e:
            self._log(f"ERROR cargando trayectoria: {e}")

    def _browse_las_in(self):
        path, _ = QFileDialog.getOpenFileName(
            self, "Nube de puntos entrada", "",
            "LAS/LAZ (*.las *.laz);;Todos (*.*)"
        )
        if path:
            self._las_in.setText(path)
            self._load_stats(path)
            self._check_ready()

    def _browse_las_out(self):
        path, _ = QFileDialog.getSaveFileName(
            self, "Nube de puntos salida", "nube_ppk.las",
            "LAS (*.las);;Todos (*.*)"
        )
        if path:
            self._las_out.setText(path)
            self._check_ready()

    def _load_stats(self, path: str):
        try:
            from core.lidar_processor import load_las, get_stats
            las = load_las(path, log=self._log)
            s = get_stats(las)
            self._stats_lbl.setText(
                f"Puntos: {s.n_points:,}   "
                f"X: [{s.x_min:.2f}, {s.x_max:.2f}]   "
                f"Y: [{s.y_min:.2f}, {s.y_max:.2f}]   "
                f"Z: [{s.z_min:.2f}, {s.z_max:.2f}]   "
                f"GPS_time: {'Sí' if s.has_gps_time else 'No'}   "
                f"RGB: {'Sí' if s.has_rgb else 'No'}"
            )
        except Exception as e:
            self._stats_lbl.setText(f"Error: {e}")

    def _show_preview(self):
        if not HAS_MPL:
            return
        path = self._las_in.text().strip()
        if not path:
            return
        try:
            from core.lidar_processor import load_las, decimate_for_preview
            las = load_las(path, log=self._log)
            pts = decimate_for_preview(las)
            ax = self._figure.clear()
            ax = self._figure.add_subplot(111, facecolor="#1e1e1e")
            sc = ax.scatter(pts[:, 0], pts[:, 1], c=pts[:, 2], s=0.3, cmap="viridis")
            ax.set_aspect("equal")
            ax.set_facecolor("#1e1e1e")
            ax.tick_params(colors="#d4d4d4", labelsize=7)
            ax.set_title("Vista XY (color = Z)", color="#d4d4d4", fontsize=9)
            self._figure.colorbar(sc, ax=ax).set_label("Z (m)", color="#d4d4d4")
            self._canvas.draw()
        except Exception as e:
            self._log(f"ERROR en vista previa: {e}")

    def _process(self):
        self._process_btn.setEnabled(False)
        self._progress.setVisible(True)
        self._worker = LidarWorker(
            self._las_in.text().strip(),
            self._las_out.text().strip(),
            self._ppk_traj,
            self._orig_traj,
        )
        self._worker.log_signal.connect(self._log)
        self._worker.finished.connect(self._done)
        self._worker.start()

    def _done(self, ok: bool):
        self._process_btn.setEnabled(True)
        self._progress.setVisible(False)
        if ok:
            self._log(f"OK Nube corregida guardada: {self._las_out.text()}")
        else:
            self._log("ERROR: el procesamiento LiDAR falló.")
