"use client";

import { Stardust } from "./Stardust";
import { useState } from "react";

export function OrbitMac() {
  const [awake, setAwake] = useState(true);
  return (
    <div className={awake ? "orbit awake" : "orbit"}>
      <Stardust awake={awake} />
      <svg viewBox="0 0 320 266" fill="none" aria-hidden="true">
        <defs>
          <linearGradient id="shell" x2="0" y2="1">
            <stop stopColor="#fff8dc" />
            <stop offset="1" stopColor="#ddbeeb" />
          </linearGradient>
          <pattern id="scan" width="4" height="4" patternUnits="userSpaceOnUse">
            <path stroke="#aadfff" opacity=".14" d="M0 1h4" />
          </pattern>
          <path id="star" d="M0-12h2v7h3v3h7v4H5v3H2v7h-4V5h-3V2h-7v-4h7v-3h3v-7h2Z" />
        </defs>
        <g stroke="#beb0ff" opacity=".55">
          <circle cx="160" cy="134" r="126" opacity=".45" />
        </g>
        <g fill="#ffdf8b" className="sparkles">
          <use href="#star" x="46" y="81" />
          <use href="#star" x="268" y="192" />
          <use href="#star" transform="translate(254 36) scale(.6)" />
          <use href="#star" transform="translate(80 213) scale(.45)" />
        </g>
        <ellipse cx="160" cy="245" rx="72" ry="6" fill="#10082e" opacity=".75" />
        <g className="machine" stroke="#120d34" strokeWidth="4" strokeLinejoin="round">
          <path fill="#917bbb" d="M97 184h130v26l-29 11H97z" />
          <path fill="#d5b8e2" d="M97 198h100v22H97z" />
          <path fill="#9f81cb" d="M183 30l48 15 7 7v135l-7 7-31 11-17-9z" />
          <path fill="#cdb0ef" stroke="none" d="m211 42 18 6 6 6v9l-24-6z" />
          <rect x="84" y="30" width="126" height="176" rx="12" fill="url(#shell)" />
          <path stroke="#fff" d="M89 160V43q0-8 8-8h101" />
          <path stroke="#b493c6" d="M90 197q1 4 8 4h99q8 0 8-8V56" />
          <rect x="96" y="46" width="102" height="99" rx="13" fill="#a387af" />
          <rect x="100" y="51" width="94" height="90" rx="12" fill="#151337" />
          <rect x="102" y="53" width="90" height="86" rx="10" fill="url(#scan)" stroke="none" />
          <g stroke="#382759" strokeWidth="3">
            {[0, 6, 12, 18, 24].map(y => <path key={y} d={`M218 ${131+y}l13-2`} />)}
            <path d="M144 168h49m-14 6h10" />
          </g>
          <path fill={awake ? "#68ffcb" : "#ffac73"} strokeWidth="2" d="M101 166h10v10h-10z" />
          <g className="face" stroke="#79ffde" strokeWidth="6">
            {awake ? (
              <>
                <path className="eyes" d="M126 79v17m42-17v17" />
                <path d="M136 105v5h5v4h12v-4h5v-5" strokeWidth="4" />
                <path stroke="#ff92bb" d="M115 103h10m44 0h10" strokeWidth="4" />
              </>
            ) : <path d="M117 95h17m25 0h17m-34 16h10" strokeWidth="4" />}
          </g>
          {!awake && <text x="219" y="39" fill="white" stroke="none" fontSize="23" fontFamily="monospace">z Z</text>}
        </g>
      </svg>
      <button type="button" role="switch" aria-checked={awake} aria-label="Preview Awake Lock" onClick={() => setAwake(!awake)}>
        Awake Lock <span /> {awake ? "On" : "Off"}
      </button>
    </div>
  );
}
