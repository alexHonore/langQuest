// Keep the microphone off the UI thread. Only input is read, so the connected
// output stays silent. The last, partial block must also reach the preview.
class Microphone extends AudioWorkletProcessor {
  constructor() {
    super();
    // Signal real input after one render quantum, then use larger blocks.
    // Retain every sample, including a stop inside that first quantum.
    this.samples = new Int16Array(128);
    this.used = 0;
    this.finished = false;
    this.port.onmessage = () => {
      this.finished = true;
      if (this.used) this.port.postMessage(this.samples.slice(0, this.used));
      this.port.postMessage(null);
    };
  }

  process(inputs) {
    if (this.finished) return false;
    const input = inputs[0]?.[0];
    if (!input) return true;
    for (let i = 0; i < input.length; i++) {
      this.samples[this.used++] = Math.round(Math.max(-1, Math.min(1, input[i])) * 32767);
      if (this.used === this.samples.length) {
        this.port.postMessage(this.samples);
        if (this.samples.length === 128) this.samples = new Int16Array(1024);
        this.used = 0;
      }
    }
    return true;
  }
}

registerProcessor('langquest-microphone', Microphone);
