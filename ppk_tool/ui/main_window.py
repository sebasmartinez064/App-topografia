"""Main application window for PPK LiDAR Suite."""

from PyQt6.QtWidgets import (
    QMainWindow, QWidget, QVBoxLayout, QHBoxLayout,
    QTabWidget, QLabel, QStatusBar, QSplitter, QFrame,
)
from PyQt6.QtCore import Qt, QSize
from PyQt6.QtGui import QFont, QPalette, QColor, QIcon

from ui.ppk_tab import PPKTab
from ui.imagery_tab import ImageryTab
from ui.lidar_tab import LidarTab
from ui.log_widget import LogWidget


DARK_STYLE = """
QMainWindow, QWidget {
    background-color: #252526;
    color: #d4d4d4;
    font-family: "Segoe UI", "Ubuntu", sans-serif;
    font-size: 10pt;
}
QGroupBox {
    border: 1px solid #3c3c3c;
    border-radius: 5px;
    margin-top: 8px;
    padding-top: 4px;
    font-weight: bold;
    color: #9cdcfe;
}
QGroupBox::title {
    subcontrol-origin: margin;
    left: 10px;
    padding: 0 4px;
}
QTabWidget::pane {
    border: 1px solid #3c3c3c;
}
QTabBar::tab {
    background: #2d2d30;
    color: #d4d4d4;
    padding: 6px 16px;
    border: 1px solid #3c3c3c;
    border-bottom: none;
}
QTabBar::tab:selected {
    background: #252526;
    color: #ffffff;
    border-bottom-color: #252526;
}
QTabBar::tab:hover { background: #37373d; }
QLineEdit, QSpinBox, QDoubleSpinBox, QComboBox {
    background: #3c3c3c;
    border: 1px solid #555;
    border-radius: 3px;
    padding: 3px 6px;
    color: #d4d4d4;
}
QLineEdit:focus, QSpinBox:focus, QDoubleSpinBox:focus {
    border: 1px solid #007acc;
}
QPushButton {
    background-color: #3c3c3c;
    border: 1px solid #555;
    border-radius: 3px;
    padding: 4px 10px;
    color: #d4d4d4;
}
QPushButton:hover { background-color: #505050; border-color: #777; }
QPushButton:pressed { background-color: #007acc; border-color: #007acc; color: white; }
QTableWidget {
    background: #1e1e1e;
    alternate-background-color: #252526;
    gridline-color: #3c3c3c;
    selection-background-color: #094771;
}
QHeaderView::section {
    background-color: #2d2d30;
    color: #9cdcfe;
    border: 1px solid #3c3c3c;
    padding: 4px;
}
QProgressBar {
    border: 1px solid #555;
    border-radius: 3px;
    text-align: center;
}
QProgressBar::chunk { background-color: #007acc; }
QCheckBox { color: #d4d4d4; }
QCheckBox::indicator:checked { background-color: #007acc; border-radius: 2px; }
QLabel { color: #d4d4d4; }
QScrollBar:vertical {
    background: #252526;
    width: 10px;
}
QScrollBar::handle:vertical {
    background: #555;
    border-radius: 5px;
    min-height: 20px;
}
"""


class Header(QWidget):
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setFixedHeight(56)
        self.setStyleSheet("background-color: #007acc;")
        layout = QHBoxLayout(self)
        layout.setContentsMargins(16, 0, 16, 0)

        title = QLabel("PPK LiDAR Suite")
        title.setStyleSheet("color: white; font-size: 18pt; font-weight: bold;")
        layout.addWidget(title)

        subtitle = QLabel("DJI Zenmuse L1/L2 · RTKLIB · Agisoft Metashape")
        subtitle.setStyleSheet("color: #cce5ff; font-size: 9pt;")
        layout.addStretch()
        layout.addWidget(subtitle)


class MainWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("PPK LiDAR Suite")
        self.setMinimumSize(QSize(1000, 720))
        self.setStyleSheet(DARK_STYLE)

        central = QWidget()
        self.setCentralWidget(central)
        root = QVBoxLayout(central)
        root.setContentsMargins(0, 0, 0, 0)
        root.setSpacing(0)

        root.addWidget(Header())

        # ── Splitter: tabs (top) + log (bottom) ───────────────────────────
        splitter = QSplitter(Qt.Orientation.Vertical)
        splitter.setHandleWidth(4)
        splitter.setStyleSheet("QSplitter::handle { background: #3c3c3c; }")

        # ── Log widget ─────────────────────────────────────────────────────
        self._log_widget = LogWidget()
        log_fn = self._log_widget.append

        # ── Tabs ───────────────────────────────────────────────────────────
        tabs = QTabWidget()

        self._ppk_tab = PPKTab(log_fn)
        self._imagery_tab = ImageryTab(log_fn)
        self._lidar_tab = LidarTab(log_fn)

        # Wire PPK trajectory to imagery and lidar tabs
        self._ppk_tab.trajectory_ready.connect(self._imagery_tab.set_trajectory)
        self._ppk_tab.trajectory_ready.connect(self._lidar_tab.set_ppk_trajectory)

        tabs.addTab(self._ppk_tab, "1. PPK (RTKLIB)")
        tabs.addTab(self._imagery_tab, "2. Imágenes / Metashape")
        tabs.addTab(self._lidar_tab, "3. Nube LiDAR")

        splitter.addWidget(tabs)

        log_wrapper = QWidget()
        log_wrapper_layout = QVBoxLayout(log_wrapper)
        log_wrapper_layout.setContentsMargins(4, 0, 4, 4)
        log_lbl = QLabel("Log de procesamiento")
        log_lbl.setStyleSheet("color: #808080; font-size: 8pt; padding: 2px 0;")
        log_wrapper_layout.addWidget(log_lbl)
        log_wrapper_layout.addWidget(self._log_widget)

        splitter.addWidget(log_wrapper)
        splitter.setSizes([520, 180])

        root.addWidget(splitter)

        # ── Status bar ─────────────────────────────────────────────────────
        sb = self.statusBar()
        sb.setStyleSheet("background:#007acc; color:white; font-size:8pt;")
        sb.showMessage("Listo — Flujo: PPK → Imágenes → LiDAR")

        log_fn("PPK LiDAR Suite iniciado.")
        log_fn("Flujo recomendado:")
        log_fn("  1. Tab PPK: carga RINEX rover + base, ejecuta RTKLIB")
        log_fn("  2. Tab Imágenes: carga .MRK, exporta CSV para Metashape o genera script automático")
        log_fn("  3. Tab LiDAR: aplica corrección PPK a la nube de puntos .las/.laz")
