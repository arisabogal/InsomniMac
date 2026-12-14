"use client";

import { useEffect, useRef } from "react";

// Project a tilted belt in two passes so its far side disappears behind the Mac.
export function Stardust({ awake }: { awake: boolean }) {
  const back = useRef<HTMLCanvasElement>(null);
  const front = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const rear = back.current!;
    const near = front.current!;
    const layers = [rear.getContext("2d"), near.getContext("2d")];
    const container = rear.parentElement!;
    const reduced = matchMedia("(prefers-reduced-motion: reduce)");
    let frame = 0, time = 0, last = 0, visible = false;
    let x = 0, y = 0, targetX = 0, targetY = 0;
    let seed = 423;
    const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
    const stars = Array.from({ length: 680 }, () => ({
      phase: random() * Math.PI * 2,
      radius: 148 + (random() - .5) ** 3 * 260,
      height: (random() - .5) ** 3 * 96,
      size: .35 + random() ** 5 * 1.65,
      color: ["#bfaaff", "#82ffed", "#fff6cf", "#b59fff"][Math.floor(random() * 4)],
    }));

    function draw(now: number) {
      frame = 0;
      const moving = awake && !reduced.matches && visible;
      if (moving) frame = requestAnimationFrame(draw);
      if (moving && now - last < 32) return;
      time += Math.min(now - last, 50) / 1000;
      last = now;
      x += (targetX - x) * .09;
      y += (targetY - y) * .09;
      for (const ctx of layers) {
        if (!ctx) continue;
        ctx.clearRect(0, 0, 416, 300);
        ctx.save();
        ctx.translate(208, 157);
        ctx.rotate(-.34 + x * .12);
        ctx.globalCompositeOperation = "lighter";
      }
      const tilt = .29 + y * .14;
      for (const star of stars) {
        const angle = star.phase + time * 32 / star.radius;
        const depth = Math.sin(angle);
        const ctx = layers[depth > 0 ? 1 : 0];
        if (!ctx) continue;
        ctx.globalAlpha = awake ? .65 + .32 * Math.sin(time * 2 + star.radius) : .2;
        ctx.fillStyle = star.color;
        ctx.fillRect(Math.cos(angle) * star.radius, depth * star.radius * tilt + star.height, star.size, star.size);
      }
      for (let i = 0; i < 3; i++) {
        const color = ["#68ffdb", "#ffc881", "#e9bcff"][i];
        for (let j = 0; j < 54; j++) {
          const angle = time * .66 + i * 2.1 - j * .006;
          const radius = 136 + i * 13;
          const ctx = layers[Math.sin(angle) > 0 ? 1 : 0];
          if (!ctx) continue;
          const px = Math.cos(angle) * radius;
          const py = Math.sin(angle) * radius * tilt;
          ctx.globalAlpha = (1 - j / 54) * (awake ? 1 : .25);
          ctx.fillStyle = color;
          ctx.fillRect(px - 1, py - 1, 2, 2);
          if (!j) {
            ctx.shadowBlur = 14;
            ctx.shadowColor = color;
            ctx.fillRect(px - 3, py - 3, 6, 6);
            ctx.shadowBlur = 0;
          }
        }
      }
      for (const ctx of layers) ctx?.restore();
    }

    function restart() {
      cancelAnimationFrame(frame);
      last = -50;
      draw(0);
    }
    function track(event: PointerEvent) {
      if (reduced.matches || !awake) return;
      const box = container.getBoundingClientRect();
      targetX = (event.clientX - box.left) / box.width * 2 - 1;
      targetY = (event.clientY - box.top) / box.height * 2 - 1;
    }
    function reset() { targetX = targetY = 0; }
    const resize = new ResizeObserver(() => {
      const scale = Math.min(3, rear.clientWidth * devicePixelRatio / 416);
      for (const canvas of [rear, near]) {
        canvas.width = 416 * scale;
        canvas.height = 300 * scale;
        canvas.getContext("2d")?.scale(scale, scale);
      }
      restart();
    });
    const observer = new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      restart();
    });
    resize.observe(container);
    observer.observe(container);
    reduced.addEventListener("change", restart);
    container.addEventListener("pointermove", track);
    container.addEventListener("pointerleave", reset);
    return () => {
      cancelAnimationFrame(frame);
      resize.disconnect();
      observer.disconnect();
      reduced.removeEventListener("change", restart);
      container.removeEventListener("pointermove", track);
      container.removeEventListener("pointerleave", reset);
    };
  }, [awake]);

  return (
    <>
      <canvas ref={back} aria-hidden="true" />
      <canvas ref={front} aria-hidden="true" className="foreground" />
    </>
  );
}
