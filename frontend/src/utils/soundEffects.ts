// Lightweight Web Audio API alert synthesizer (zero external audio files required)

let audioCtx: AudioContext | null = null;

function getCtx(): AudioContext | null {
  if (typeof window === 'undefined') return null;
  const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!Ctx) return null;
  if (!audioCtx) {
    audioCtx = new Ctx();
  }
  if (audioCtx.state === 'suspended') {
    audioCtx.resume().catch(() => {});
  }
  return audioCtx;
}

function playTone(
  freq: number,
  startOffsetSec: number,
  durationSec: number,
  type: OscillatorType = 'sine',
  gainPeak = 0.08
): void {
  const ctx = getCtx();
  if (!ctx) return;
  try {
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, ctx.currentTime + startOffsetSec);
    gain.gain.setValueAtTime(0.0001, ctx.currentTime + startOffsetSec);
    gain.gain.exponentialRampToValueAtTime(gainPeak, ctx.currentTime + startOffsetSec + 0.02);
    gain.gain.exponentialRampToValueAtTime(
      0.0001,
      ctx.currentTime + startOffsetSec + durationSec
    );
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(ctx.currentTime + startOffsetSec);
    osc.stop(ctx.currentTime + startOffsetSec + durationSec + 0.02);
  } catch {
    // Browser autoplay policy or unavailable audio device
  }
}

export function playAccidentAlertBeep(): void {
  playTone(880, 0.0, 0.14, 'sawtooth', 0.07);
  playTone(660, 0.16, 0.14, 'sawtooth', 0.07);
  playTone(880, 0.32, 0.18, 'sawtooth', 0.08);
}

export function playEmergencySirenPulse(): void {
  playTone(740, 0.0, 0.22, 'triangle', 0.055);
  playTone(980, 0.24, 0.22, 'triangle', 0.055);
  playTone(740, 0.48, 0.22, 'triangle', 0.05);
}

export function playSecurityAlertTone(): void {
  playTone(580, 0.0, 0.12, 'square', 0.045);
  playTone(440, 0.14, 0.16, 'square', 0.045);
}
