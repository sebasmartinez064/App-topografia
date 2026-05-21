#!/usr/bin/env python3
"""
PPK LiDAR Suite — entrada principal.

Uso:
    python main.py

Requisitos:
    pip install -r requirements.txt
    RTKLIB instalado (rtkpost en PATH): https://rtklib.com
"""

import sys
import os

# Asegurar que los módulos del proyecto se importen correctamente
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PyQt6.QtWidgets import QApplication
from PyQt6.QtCore import Qt
from PyQt6.QtGui import QFont

from ui.main_window import MainWindow


def main():
    app = QApplication(sys.argv)
    app.setApplicationName("PPK LiDAR Suite")
    app.setOrganizationName("GeoTopo")
    app.setApplicationVersion("1.0.0")

    font = QFont("Segoe UI", 10)
    app.setFont(font)

    window = MainWindow()
    window.show()

    sys.exit(app.exec())


if __name__ == "__main__":
    main()
