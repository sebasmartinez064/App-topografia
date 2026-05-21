"""PPK processing tab: configure RINEX files and run RTKLIB."""

import os
from pathlib import Path
from PyQt6.QtWidgets import (
    QWidget, QVBoxLayout, QHBoxLayout, QGroupBox, QLabel,
    QLineEdit, QPushButton, QFileDialog, QDoubleSpinBox,
    QCheckBox, QProgressBar, QFrame, QSpacerItem, QSizePolicy,
    QMessageBox, QComboBox,
)
from PyQt6.QtCore import Qt, QThread, pyqtSignal
from PyQt6.QtGui import QFont

from core.ppk_processor import PPKProcessor
from core.trajectory import parse_pos_file


class PPKWorker(QThread):
    log_signal = pyqtSignal(str)
    finished = pyqtSignal(bool, str)   # success, pos_path

    def __init__(self, processor, kwargs):
        super().__init__()
        self.processor = processor
        self.kwargs = kwargs

    def run(self):
        self.processor.log = lambda msg: self.log_signal.emit(msg)
        ok = self.processor.process(**self.kwargs)
        self.finished.emit(ok, self.kwargs["output_pos"])


class FileRow(QWidget):
    def __init__(self, label: str, filter_: str, parent=None):
        super().__init__(parent)
        layout = QHBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        lbl = QLabel(label)
        lbl.setMinimumWidth(140)
        self._edit = QLineEdit()
        self._edit.setPlaceholderText("Sin seleccionar …")
        btn = QPushButton("Buscar")
        btn.setMaximumWidth(70)
        btn.clicked.connect(lambda: self._browse(filter_))
        layout.addWidget(lbl)
        layout.addWidget(self._edit)
        layout.addWidget(btn)

    def _browse(self, filter_: str):
        path, _ = QFileDialog.getOpenFileName(self, "Seleccionar archivo", "", filter_)
        if path:
            self._edit.setText(path)

    @property
    def path(self) -> str:
        return self._edit.text().strip()

    @path.setter
    def path(self, v: str):
        self._edit.setText(v)


class MultiFileRow(QWidget):
    def __init__(self, label: str, filter_: str, parent=None):
        super().__init__(parent)
        layout = QHBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        lbl = QLabel(label)
        lbl.setMinimumWidth(140)
        self._edit = QLineEdit()
        self._edit.setPlaceholderText("Sin seleccionar …")
        btn = QPushButton("Buscar")
        btn.setMaximumWidth(70)
        btn.clicked.connect(lambda: self._browse(filter_))
        layout.addWidget(lbl)
        layout.addWidget(self._edit)
        layout.addWidget(btn)

    def _browse(self, filter_: str):
        paths, _ = QFileDialog.getOpenFileNames(self, "Seleccionar archivos", "", filter_)
        if paths:
            self._edit.setText(";".join(paths))

    @property
    def paths(self) -> list[str]:
        raw = self._edit.text().strip()
        return [p for p in raw.split(";") if p.strip()] if raw else []


class PPKTab(QWidget):
    trajectory_ready = pyqtSignal(object)   # emits Trajectory object

    def __init__(self, log_fn, parent=None):
        super().__init__(parent)
        self._log = log_fn
        self._processor = PPKProcessor(log_fn)
        self._worker = None
        self._build_ui()

    def _build_ui(self):
        root = QVBoxLayout(self)
        root.setSpacing(12)

        # ── RTKLIB path ────────────────────────────────────────────────────
        rtklib_box = QGroupBox("Configuración RTKLIB")
        rtklib_layout = QVBoxLayout(rtklib_box)

        rtkpath_row = QHBoxLayout()
        rtkpath_lbl = QLabel("rtkpost ejecutable:")
        rtkpath_lbl.setMinimumWidth(140)
        self._rtkpost_edit = QLineEdit()
        self._rtkpost_edit.setPlaceholderText("Auto-detectado" if self._processor.rtkpost_path else
                                               "No encontrado – selecciona manualmente")
        if self._processor.rtkpost_path:
            self._rtkpost_edit.setText(self._processor.rtkpost_path)
        rtkpath_btn = QPushButton("Buscar")
        rtkpath_btn.setMaximumWidth(70)
        rtkpath_btn.clicked.connect(self._browse_rtkpost)
        rtkpath_row.addWidget(rtkpath_lbl)
        rtkpath_row.addWidget(self._rtkpost_edit)
        rtkpath_row.addWidget(rtkpath_btn)
        rtklib_layout.addLayout(rtkpath_row)

        status_lbl = QLabel(
            "RTKLIB detectado ✓" if self._processor.is_rtklib_available
            else "RTKLIB NO detectado. Descárgalo en https://rtklib.com"
        )
        status_lbl.setStyleSheet(
            "color: #4ec9b0;" if self._processor.is_rtklib_available else "color: #f48771;"
        )
        rtklib_layout.addWidget(status_lbl)
        root.addWidget(rtklib_box)

        # ── Archivos RINEX ─────────────────────────────────────────────────
        files_box = QGroupBox("Archivos RINEX")
        files_layout = QVBoxLayout(files_box)
        rinex_filter = "RINEX (*.obs *.OBS *.rnx *.RNX *.21O *.22O *.23O *.24O *.25O *.*o *.*O);;Todos (*.*)"
        nav_filter = "Navegación (*.nav *.NAV *.hnav *.gnav *.21N *.22N *.23N *.*n *.*N *.sp3 *.SP3);;Todos (*.*)"

        self._rover_row = FileRow("Rover (dron):", rinex_filter)
        self._base_row = FileRow("Base estación:", rinex_filter)
        self._nav_row = MultiFileRow("Efemérides (.nav):", nav_filter)
        self._output_row = FileRow("Salida (.pos):", "Solución PPK (*.pos);;Todos (*.*)")

        for row in [self._rover_row, self._base_row, self._nav_row, self._output_row]:
            files_layout.addWidget(row)
        root.addWidget(files_box)

        # ── Coordenadas base ───────────────────────────────────────────────
        base_box = QGroupBox("Coordenadas conocidas de la base (WGS84 / dejar en 0 para auto-detect)")
        base_layout = QHBoxLayout(base_box)

        def _spin(label, rng, decimals):
            w = QWidget()
            l = QHBoxLayout(w)
            l.setContentsMargins(0, 0, 0, 0)
            lbl = QLabel(label)
            lbl.setMinimumWidth(70)
            spin = QDoubleSpinBox()
            spin.setRange(*rng)
            spin.setDecimals(decimals)
            spin.setValue(0.0)
            spin.setMinimumWidth(140)
            l.addWidget(lbl)
            l.addWidget(spin)
            return w, spin

        lat_w, self._base_lat = _spin("Lat (°):", (-90, 90), 10)
        lon_w, self._base_lon = _spin("Lon (°):", (-180, 180), 10)
        alt_w, self._base_alt = _spin("Alt (m):", (-1000, 9000), 4)

        base_layout.addWidget(lat_w)
        base_layout.addWidget(lon_w)
        base_layout.addWidget(alt_w)
        root.addWidget(base_box)

        # ── Opciones ───────────────────────────────────────────────────────
        opts_box = QGroupBox("Opciones de procesamiento")
        opts_layout = QHBoxLayout(opts_box)
        self._combined_chk = QCheckBox("Solución combinada (forward + backward)")
        self._combined_chk.setChecked(True)
        opts_layout.addWidget(self._combined_chk)
        opts_layout.addStretch()
        root.addWidget(opts_box)

        # ── Botón ejecutar ─────────────────────────────────────────────────
        self._run_btn = QPushButton("Ejecutar PPK")
        self._run_btn.setMinimumHeight(40)
        self._run_btn.setStyleSheet("""
            QPushButton {
                background-color: #0e639c;
                color: white;
                font-weight: bold;
                border-radius: 4px;
            }
            QPushButton:hover { background-color: #1177bb; }
            QPushButton:disabled { background-color: #555; color: #999; }
        """)
        self._run_btn.clicked.connect(self._run_ppk)
        root.addWidget(self._run_btn)

        self._progress = QProgressBar()
        self._progress.setRange(0, 0)
        self._progress.setVisible(False)
        root.addWidget(self._progress)

        root.addStretch()

    def _browse_rtkpost(self):
        path, _ = QFileDialog.getOpenFileName(
            self, "Seleccionar rtkpost",
            "",
            "Ejecutable (rtkpost rnx2rtkp rtkpost.exe rnx2rtkp.exe);;Todos (*)"
        )
        if path:
            self._rtkpost_edit.setText(path)
            self._processor.set_rtkpost_path(path)

    def _run_ppk(self):
        rtkpath = self._rtkpost_edit.text().strip()
        if rtkpath:
            self._processor.set_rtkpost_path(rtkpath)

        if not self._processor.is_rtklib_available:
            QMessageBox.critical(self, "RTKLIB no encontrado",
                                 "Selecciona el ejecutable rtkpost manualmente.")
            return

        rover = self._rover_row.path
        base = self._base_row.path
        navs = self._nav_row.paths
        output = self._output_row.path

        missing = []
        if not rover: missing.append("Rover RINEX")
        if not base: missing.append("Base RINEX")
        if not output: missing.append("Archivo de salida")
        if missing:
            QMessageBox.warning(self, "Faltan archivos",
                                "Por favor completa:\n• " + "\n• ".join(missing))
            return

        kwargs = dict(
            rover_obs=rover,
            base_obs=base,
            nav_files=navs,
            output_pos=output,
            base_lat=self._base_lat.value(),
            base_lon=self._base_lon.value(),
            base_alt=self._base_alt.value(),
            use_combined_forward_backward=self._combined_chk.isChecked(),
        )

        self._run_btn.setEnabled(False)
        self._progress.setVisible(True)

        self._worker = PPKWorker(self._processor, kwargs)
        self._worker.log_signal.connect(self._log)
        self._worker.finished.connect(self._ppk_done)
        self._worker.start()

    def _ppk_done(self, success: bool, pos_path: str):
        self._run_btn.setEnabled(True)
        self._progress.setVisible(False)

        if success:
            self._log(f"OK PPK completado: {pos_path}")
            try:
                traj = parse_pos_file(pos_path)
                self._log(f"OK Trayectoria cargada: {traj.n_points} puntos, "
                          f"fix={traj.fix_ratio*100:.1f}%")
                self.trajectory_ready.emit(traj)
            except Exception as e:
                self._log(f"ERROR al parsear .pos: {e}")
        else:
            self._log("ERROR: PPK falló. Revisa el log arriba.")
