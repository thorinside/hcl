# HCl (disting NT plug-in)

A TB-303-inspired resonant lowpass filter for the Expert Sleepers disting NT.

## Sound Character

HCl emulates the distinctive "acid" sound of the Roland TB-303:
- **18dB/octave slope** - Mismatched first pole (like the 303's half-value capacitor)
- **Squelchy resonance** - High resonance without self-oscillation
- **Per-stage saturation** - Transistor-style soft clipping in the ladder
- **Diode overdrive** - Post-filter distortion for grit and bite

## Pages / Parameters

### `Program` page
- `Cutoff`: Filter cutoff frequency (20–18000 Hz, log scale)
- `Resonance`: Resonance amount (0–100%)
- `Drive`: Input drive / saturation (0–100%)
- `Output`: Output level trim (0–150%)
- `Cream`: Cream mode toggle (adds low-shelf boost + soft saturation)

### `Routing` page
- `L Audio`: Left audio input bus
- `R Audio`: Right audio input bus (normalled from L if silent)
- `V/Oct`: Cutoff pitch CV (1V/octave)
- `Cutoff CV`: Linear cutoff modulation (±5V)
- `Reso CV`: Resonance modulation (±5V)
- `Drive CV`: Drive modulation (±5V)
- `Cream Gate`: Gate input for cream mode (>0.5V = on)
- `L Out`, `R Out`: Audio output buses
- `L Out mode`, `R Out mode`: Add/Replace output mode

## Usage Tips

For classic acid sounds:
1. Use a **sawtooth** oscillator in the bass range
2. Patch a **decay envelope** to `Cutoff CV`
3. Set `Resonance` to 70–90%
4. Set `Cutoff` fairly low (200–800 Hz)
5. Adjust `Drive` for grit

The squelch comes from the envelope sweeping the cutoff on each note.

## Build

Requires:
- [Faust](https://faust.grame.fr/) compiler
- ARM toolchain (`arm-none-eabi-gcc`) for hardware builds
- Python 3 for build scripts

```bash
# Hardware build (.o for SD card)
make hardware

# Desktop build (.dylib for nt_emu testing)
make test

# Both
make
```

## Project Structure

```
hcl.dsp              # Faust DSP source
Makefile             # Dual-target build system
faust/
  nt_arch.cpp        # disting NT architecture (patched for nt_emu)
  apply_metadata.py  # Custom I/O naming from declare statements
distingNT_API/       # Expert Sleepers API (submodule)
```

## License

MIT License - See LICENSE file for details.
