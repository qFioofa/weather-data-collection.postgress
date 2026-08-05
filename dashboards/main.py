#!/usr/bin/env python3

import argparse
import os
import sys

import pandas as pd
import matplotlib
import matplotlib.pyplot as plt
import seaborn as sns
import pg8000.native

matplotlib.use("Agg")
PARAMS = {
    "temperature_2m": "Temperature (2 m)",
    "relative_humidity_2m": "Relative Humidity (2 m)",
    "rain": "Rain",
    "wind_speed_10m": "Wind Speed (10 m)",
    "wind_direction_10m": "Wind Direction (10 m)",
}
PLOTS_DIR = os.path.join(os.path.dirname(__file__), "plots")


def load_from_db():
    conn = pg8000.native.Connection(
        user=os.getenv("PGUSER", "postgres"),
        password=os.getenv("PGPASSWORD", "postgres"),
        host=os.getenv("PGHOST", "localhost"),
        port=int(os.getenv("PGPORT", "5432")),
        database=os.getenv("PGDATABASE", "postgres"),
    )
    out = {}
    try:
        for code, disp in PARAMS.items():
            rows = conn.run(f'SELECT "Город", "Дата", "{disp}" FROM v_{code}')
            out[code] = pd.DataFrame(rows, columns=["Город", "Дата", "value"])
    finally:
        conn.close()
    return out


def load_demo():
    import numpy as np
    ts = pd.date_range("2024-06-24", periods=40, freq="3min")
    out = {}
    for i, code in enumerate(PARAMS):
        frames = []
        for city in ("Москва", "Казань"):
            v = np.sin(np.arange(40) / 5 + i) * 10 + 20 + hash(city) % 5
            frames.append(pd.DataFrame({"Город": city, "Дата": ts, "value": v}))
        out[code] = pd.concat(frames, ignore_index=True)
    return out


def plot(data):
    sns.set_theme(style="whitegrid")
    os.makedirs(PLOTS_DIR, exist_ok=True)

    cities = sorted({c for df in data.values() for c in df["Город"].unique()})
    if not cities:
        sys.exit("Нет данных: сначала запусти сбор (ex01) и дай ему накопиться.")

    for city in cities:
        fig, axes = plt.subplots(len(PARAMS), 1, figsize=(11, 2.2 * len(PARAMS)),
                                 sharex=True)
        for ax, (code, disp) in zip(axes, PARAMS.items()):
            df = data[code]
            df = df[df["Город"] == city].sort_values("Дата")
            ax.plot(pd.to_datetime(df["Дата"]), df["value"], marker=".")
            ax.set_ylabel(disp, fontsize=8)
        axes[-1].set_xlabel("Дата")
        fig.suptitle(f"Погода: {city}")
        fig.tight_layout()
        path = os.path.join(PLOTS_DIR, f"{city}.png")
        fig.savefig(path, dpi=110)
        plt.close(fig)
        print("saved", path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--demo", action="store_true")
    args = ap.parse_args()
    plot(load_demo() if args.demo else load_from_db())
