import { useEffect, useState } from 'react';

/**
 * One full-screen overlay at a time.
 *
 * Android hands input to a single dialog window. Two overlays on screen together (the permission
 * gate's Modal with the welcome card's Modal on top of it) left the top card on screen with taps
 * that never reached the app: «ابدأ» did nothing on the phone. So every overlay asks for a slot
 * here, only the highest-priority one that wants it renders, and the rest wait their turn.
 */
export type OverlayKey = 'gate' | 'restore' | 'welcome' | 'update' | 'guide';

const ORDER: OverlayKey[] = ['gate', 'restore', 'welcome', 'update', 'guide'];
const want: Partial<Record<OverlayKey, boolean>> = {};
const subs = new Set<() => void>();

const notify = () => { subs.forEach((f) => { try { f(); } catch {} }); };
const winner = (): OverlayKey | undefined => ORDER.find((k) => want[k]);

/** `wants` is "this overlay has something to show"; the return value is "and it may show it now". */
export function useOverlaySlot(key: OverlayKey, wants: boolean): boolean {
  const [, bump] = useState(0);
  useEffect(() => {
    const f = () => bump((x) => x + 1);
    subs.add(f);
    return () => { subs.delete(f); };
  }, []);
  useEffect(() => {
    if (!wants) { if (want[key]) { want[key] = false; notify(); } return; }
    if (!want[key]) { want[key] = true; notify(); }
  }, [key, wants]);
  useEffect(() => () => { if (want[key]) { want[key] = false; notify(); } }, [key]);
  // Before anything has registered (the first frame after mount) the overlay that wants the slot
  // shows straight away, so the gate never lets a frame of the app through.
  const w = winner();
  return wants && (w === key || w === undefined);
}
