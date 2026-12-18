"""Gráficos de resultado do README, com os valores publicados no dashboard.

Uso: python docs/gerar_graficos.py
"""

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

SAIDA = Path(__file__).resolve().parent
AZUL, LARANJA, CINZA, TINTA, TINTA_SUAVE = "#2a78d6", "#eb6834", "#b9b8b2", "#0b0b0b", "#52514e"

# Receita líquida por categoria, em milhões de dólares.
CATEGORIAS = {"Bikes": 94.65, "Components": 11.80, "Clothing": 2.12, "Accessories": 1.27}
# Margem % por ano e canal.
ANOS = ["2011", "2012", "2013", "2014"]
MARGEM = {"Online": [39.91, 37.28, 40.00, 41.45], "Revenda": [0.97, -5.29, -2.85, -0.24]}


def br(valor: float, casas: int = 1) -> str:
    return f"{valor:.{casas}f}".replace(".", ",")


def figura(titulo: str, subtitulo: str):
    fig, ax = plt.subplots(figsize=(9, 4.2), layout="constrained")
    fig.get_layout_engine().set(rect=(0, 0, 1, 0.8))
    fig.text(0.015, 0.965, titulo, va="top", fontsize=14, fontweight="bold", color=TINTA)
    fig.text(0.015, 0.885, subtitulo, va="top", fontsize=10.5, color=TINTA_SUAVE)
    ax.spines[["top", "right"]].set_visible(False)
    ax.tick_params(length=0, labelsize=10)
    return fig, ax


def salvar(fig, nome: str) -> None:
    fig.savefig(SAIDA / nome, dpi=170, facecolor="white")
    plt.close(fig)


def receita_por_categoria() -> None:
    total = sum(CATEGORIAS.values())
    fig, ax = figura("Bicicletas concentram a receita", "Receita líquida por categoria, 2011 a 2014 (US$)")
    marcas = ax.barh(list(CATEGORIAS), list(CATEGORIAS.values()),
                     color=[AZUL, CINZA, CINZA, CINZA], height=0.66)
    ax.bar_label(marcas, [f"{br(v)} mi  ({br(v / total * 100)}%)" for v in CATEGORIAS.values()],
                 padding=5, color=TINTA)
    ax.invert_yaxis()
    ax.set_xlim(0, max(CATEGORIAS.values()) * 1.25)
    ax.xaxis.set_visible(False)
    ax.spines["bottom"].set_visible(False)
    salvar(fig, "receita_categoria.png")


def margem_por_canal() -> None:
    fig, ax = figura("A revenda quase não gera margem", "Margem sobre a receita líquida, por ano e canal")
    for desloc, (canal, cor) in zip((-0.2, 0.2), (("Online", AZUL), ("Revenda", LARANJA))):
        marcas = ax.bar([i + desloc for i in range(len(ANOS))], MARGEM[canal],
                        width=0.38, color=cor, label=canal)
        ax.bar_label(marcas, [f"{br(v)}%" for v in MARGEM[canal]], padding=3, fontsize=9.5, color=TINTA)
    ax.axhline(0, color=TINTA_SUAVE, linewidth=0.8)
    ax.set_xticks(range(len(ANOS)), ANOS)
    ax.set_ylim(-10, 56)
    ax.yaxis.set_visible(False)
    ax.spines[["left", "bottom"]].set_visible(False)
    ax.legend(frameon=False, ncols=2, loc="upper right")
    salvar(fig, "margem_canal.png")


if __name__ == "__main__":
    receita_por_categoria()
    margem_por_canal()
