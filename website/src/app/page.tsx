import Image from "next/image";
import { MenuDemo } from "@/components/MenuDemo";

const githubUrl = "https://github.com/arisabogal/InsomniMac";

function GitHubIcon() {
  return (
    <svg aria-hidden="true" viewBox="0 0 24 24" fill="currentColor">
      <path d="M12 .7a11.5 11.5 0 0 0-3.64 22.4c.58.1.79-.25.79-.56v-2.23c-3.22.7-3.9-1.37-3.9-1.37-.52-1.34-1.28-1.7-1.28-1.7-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.77 2.7 1.26 3.36.96.1-.75.4-1.26.73-1.55-2.57-.3-5.27-1.29-5.27-5.7 0-1.27.45-2.3 1.19-3.11-.12-.3-.52-1.47.11-3.07 0 0 .97-.31 3.16 1.19a10.98 10.98 0 0 1 5.76 0c2.2-1.5 3.16-1.2 3.16-1.2.63 1.61.23 2.79.11 3.08.74.81 1.19 1.84 1.19 3.1 0 4.43-2.7 5.4-5.28 5.7.42.36.79 1.07.79 2.16v3.2c0 .31.2.67.8.56A11.5 11.5 0 0 0 12 .7Z" />
    </svg>
  );
}

function Brand() {
  return (
    <a className="brand" href="#top">
      <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
        <path d="M3 1h18v2h1v17h-2v2h2v2H2v-2h2v-2H2V3h1z" />
        <path fill="#09092d" d="M5 4h14v10H5zm9 13h5v1h-5zM5 20h14v2H5z" />
        <path fill="#74fce1" d="M8 6h2v4H8zm6 0h2v4h-2zm-4 5h4v1h-4z" />
      </svg>
      InsomniMac
    </a>
  );
}

function Download() {
  return (
    <a className="button download" href="/downloads/InsomniMac.zip" download>
      <svg viewBox="0 0 24 24" aria-hidden="true" fill="currentColor">
        <path d="M17.1 1c.2 2.6-2.1 5.2-4.8 5.1C12 3.7 14.4 1.2 17.1 1ZM21 8.3c-4 2.3-3.5 7.2.6 8.9-1 2.6-2.9 5.8-5 5.8-1.5 0-2.2-1-4.2-1s-2.9 1-4.3 1C5.6 23 2 16.9 2 12.6c0-3.9 2.6-6.3 5.7-6.3 1.7 0 3.1 1.1 4.4 1.1 1.1 0 3-1.2 4.8-1.2 1.7 0 3.2.7 4.1 2.1Z" />
      </svg>
      Download for Mac
    </a>
  );
}

export default function Home() {
  return (
    <div id="top">
      <header className="wrap">
        <Brand />
        <nav aria-label="Primary">
          <a href="#features">Features</a>
          <a href="#demo">Live demo</a>
          <a className="github" href={githubUrl}><GitHubIcon /> GitHub</a>
        </nav>
      </header>
      <main>
        <section className="hero">
          <Image className="scene" src="/night.webp" alt="" fill priority unoptimized />
          <div className="wrap">
            <div className="copy">
              <h1>Keep your Mac <span>awake.</span>
                <svg viewBox="0 0 47 10" aria-hidden="true" fill="currentColor" fillRule="evenodd">
                  <path id="letter-a" d="M1 3h6v1h1v6H1V9H0V7h1V6h5V5H1zm1 4v1h4V7z" />
                  <path d="M9 3h2v5h1V5h2v3h1V3h2v6h-1v1h-3V9h-1v1h-2V9H9z" />
                  <use href="#letter-a" x="18" />
                  <path d="M27 0h2v5h2V4h1V3h3v1h-1v1h-1v1h-1v1h1v1h1v1h1v1h-3V9h-1V8h-2v2h-2zM37 3h6v1h1v3h-6v1h5v2h-6V9h-1V4h1zm1 2v1h4V5zm7 3h2v2h-2z" />
                </svg></h1>
              <p>InsomniMac keeps your Mac awake so remote sessions and coding agents stay connected while you’re away.</p>
              <div className="actions">
                <Download />
                <a href="#demo" className="button demo-link">
                  <svg viewBox="0 0 20 20" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="1.6">
                    <path d="M5 3 16 10 5 17Z" strokeLinejoin="round" />
                  </svg>
                  Try the demo
                </a>
              </div>
              <small>Free &amp; open source · macOS 26.2+ · Intel &amp; Apple silicon</small>
            </div>
          </div>
        </section>

        <section className="wrap features" id="features" aria-label="Features">
          <article>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M8 2h8v2H8zm-2 2h2v6H6zm10 0h2v6h-2zM4 10h16v12H4z" />
              <path fill="var(--sky)" d="M10 13h4v3h-1v3h-2v-3h-1z" />
            </svg>
            <h2>Awake Lock</h2>
            <p>Prevent idle sleep with one shortcut. InsomniMac checks every five seconds and restores the lock if needed.</p>
          </article>
          <article>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path fillRule="evenodd" d="M2 4h20v14H2zm2 2v10h16V6zm-4 13h24v2H0zM9 8h2v4H9zm4 0h2v4h-2z" />
            </svg>
            <h2>Closed-lid mode</h2>
            <p>Choose to keep your MacBook awake with the lid closed. Plug it in before you head out.</p>
          </article>
          <article>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path fillRule="evenodd" d="M2 3h20v17H2zm2 5v10h16V8zm2 2h2v2H6zm2 2h2v2H8zm-2 2h2v2H6zm6 0h5v2h-5z" />
            </svg>
            <h2>Agent integration</h2>
            <p>Share Remote Mode with supported coding agents so they know when to send screenshots or recordings.</p>
          </article>
        </section>

        <section className="wrap demo" id="demo">
          <div>
            <h2>Try the menu bar.</h2>
            <p>Toggle Awake Lock, change the shortcut, or drag the little Mac around. Everything in this demo stays in your browser.</p>
            <div className="keys">
              Default shortcut
              <kbd>⌘</kbd><kbd>⇧</kbd><kbd>\</kbd>
            </div>
            <Download />
          </div>
          <MenuDemo />
        </section>
      </main>
      <footer className="wrap">
        <Brand />
        <a href={githubUrl}>View source on GitHub ↗</a>
      </footer>
    </div>
  );
}
