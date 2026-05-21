from PyQt6.QtWidgets import QTextEdit, QWidget, QVBoxLayout, QPushButton, QHBoxLayout
from PyQt6.QtCore import Qt
from PyQt6.QtGui import QTextCursor, QFont, QColor


class LogWidget(QWidget):
    def __init__(self, parent=None):
        super().__init__(parent)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)

        self._text = QTextEdit()
        self._text.setReadOnly(True)
        self._text.setFont(QFont("Consolas,Monospace", 9))
        self._text.setStyleSheet(
            "QTextEdit { background: #1e1e1e; color: #d4d4d4; border: none; }"
        )
        layout.addWidget(self._text)

        btn_bar = QHBoxLayout()
        btn_bar.setContentsMargins(0, 2, 0, 0)
        clear_btn = QPushButton("Limpiar log")
        clear_btn.setMaximumWidth(120)
        clear_btn.clicked.connect(self._text.clear)
        btn_bar.addWidget(clear_btn)
        btn_bar.addStretch()
        layout.addLayout(btn_bar)

    def append(self, message: str) -> None:
        if message.startswith("ERROR"):
            color = "#f48771"
        elif message.startswith("OK") or "✓" in message or "completado" in message.lower():
            color = "#4ec9b0"
        elif message.startswith("  ") or message.startswith("Ejecutando"):
            color = "#9cdcfe"
        else:
            color = "#d4d4d4"

        html = f'<span style="color:{color}">{message}</span>'
        self._text.append(html)
        self._text.moveCursor(QTextCursor.MoveOperation.End)
