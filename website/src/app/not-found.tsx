import type { Metadata } from "next";
import {
  CountdownWidget,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { GhostPill, PrimaryPill } from "@/components/mosaic";

export const metadata: Metadata = {
  title: "Page Not Found",
  description: "The page you requested could not be found on AI Widget Maker.",
};

export default function NotFound() {
  return (
    <main className="wallpaper relative flex-1 overflow-hidden">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 opacity-40"
        style={{
          backgroundImage: "radial-gradient(var(--surface-3) 1.5px, transparent 1.5px)",
          backgroundSize: "30px 30px",
        }}
      />
      {/* scattered widgets */}
      <div aria-hidden="true" className="absolute left-[4%] top-32 hidden w-56 -rotate-6 lg:block">
        <MeetingWidget interactive={false} className="p-3" />
      </div>
      <div aria-hidden="true" className="absolute right-[4%] top-40 hidden w-56 rotate-3 lg:block">
        <CountdownWidget interactive={false} className="p-3" />
      </div>
      <div aria-hidden="true" className="absolute bottom-16 left-[8%] hidden w-52 rotate-2 lg:block">
        <PickleballWidget interactive={false} className="p-3" />
      </div>
      <div aria-hidden="true" className="absolute bottom-20 right-[7%] hidden w-60 -rotate-2 lg:block">
        <WaterWidget interactive={false} className="p-3" />
      </div>

      <div className="relative mx-auto flex w-full max-w-3xl flex-col items-center px-4 pb-24 pt-44 text-center sm:px-6 sm:pt-52">
        <p className="ghost-num text-[120px] font-black leading-none sm:text-[170px]" aria-hidden="true">
          404
        </p>
        <h1 className="mt-2 text-4xl font-black tracking-[-0.02em] sm:text-5xl">
          This widget doesn’t exist.
        </h1>
        <p className="mt-4 max-w-md text-base leading-relaxed text-muted">
          The page you’re looking for moved or never shipped — unlike your Home Screen
          widgets, which are right where you left them.
        </p>
        <p className="mt-4 font-mono text-[11px] font-bold tracking-widest text-muted">
          ERROR 404 · NOT FOUND
        </p>
        <div className="mt-8 flex flex-wrap justify-center gap-3">
          <PrimaryPill href="/">Back to Home</PrimaryPill>
          <GhostPill href="/support/">Visit Support</GhostPill>
        </div>
        <div className="mt-10 grid w-full max-w-lg gap-4 sm:grid-cols-2 lg:hidden">
          <WaterWidget />
          <PickleballWidget />
        </div>
      </div>
    </main>
  );
}
