// HCl - 4-pole resonant LP for disting NT
//
// INPUTS (accent = assumed Eurorack ±5V or 0-10V):
//   1. L audio      - left input
//   2. R audio      - right input (normalled from L if silent)
//   3. V/Oct CV     - cutoff pitch mod, 1V/octave, 0V = base cutoff
//   4. Cutoff CV    - linear cutoff mod, ±5V = ±full range
//   5. Resonance CV - resonance mod, ±5V = ±full range  
//   6. Drive CV     - drive mod, ±5V = ±full range
//   7. Cream CV     - gate input, >0.5V engages cream mode
//
// OUTPUTS:
//   1. L out
//   2. R out

import("stdfaust.lib");

//============================================================
// PARAMETERS (knob controls)
//============================================================

// Cutoff base frequency
// Range: 20-18000 Hz (log scale)
// Unit: Hz
cutoff_base = hslider("[0]Cutoff[scale:log]", 500, 20, 18000, 1) : si.smoo;

// Resonance amount
// Range: 0.0-1.0 (normalized)
// 0.0 = no resonance, 1.0 = self-oscillation threshold
resonance_base = hslider("[1]Resonance", 0.5, 0, 1.0, 0.001) : si.smoo;

// Input drive / saturation
// Range: 0.0-1.0 (normalized)
// 0.0 = clean, 1.0 = heavy saturation
drive_base = hslider("[2]Drive", 0.25, 0, 1, 0.01) : si.smoo;

// Output level trim
// Range: 0.0-1.5 (gain multiplier)
// Compensates for volume changes at high resonance
output_level = hslider("[3]Output", 0.7, 0, 1.5, 0.01) : si.smoo;

// Cream mode toggle
// 0 = off, 1 = on (adds low-shelf + soft saturation)
cream_mode = checkbox("[4]Cream");

//============================================================
// CV SCALING
// Assumed: Eurorack ±5V normalized to ±1.0 by hardware
//============================================================

// V/Oct: 1V/octave (pass through directly)
// Cutoff CV: ±1.0 (±5V) maps to ±1.0 multiplier on log scale
// Resonance CV: ±1.0 (±5V) maps to ±0.5 resonance offset
// Drive CV: ±1.0 (±5V) maps to ±0.5 drive offset

cv_cutoff_scale = 1.0;    // ±5V = ±1 octave additional
cv_reso_scale = 0.5;      // ±5V = ±0.5 resonance
cv_drive_scale = 0.5;     // ±5V = ±0.5 drive

//============================================================
// V/OCT TO HZ
//============================================================

// 0V = base cutoff, +1V = 2x freq, -1V = 0.5x freq
voct_to_hz(base_hz, voct) = base_hz * pow(2, voct);

//============================================================
// NONLINEARITIES
//============================================================

// Soft clipping - diode-style asymmetric
diode_clip(x) = select2(x > 0,
    -1 + exp(max(-4, x)),           // negative: exponential
    1 - exp(min(4, -x * 1.2))       // positive: slightly harder
) : *(0.5);

// Transistor-style saturation for each ladder stage
stage_sat(x) = x / (1 + abs(x) * 0.15);

// Output diode overdrive - key to acid sound
diode_overdrive(drv, x) = x : *(1 + drv * 8) : diode_clip : *(1 + drv);

//============================================================
// TB-303 STYLE LADDER (18dB/oct effective)
// First pole at higher frequency (mismatched), prevents self-oscillation
//============================================================

ladder(fc, reso, drv, x) = (s1, s2, s3, s4) : (!,!,!,_) : diode_overdrive(drv)
letrec {
    // First pole tuned ~1.5 octaves higher (303 quirk)
    'fc1 = min(fc * 2.8, ma.SR * 0.49);
    'fc234 = min(fc, ma.SR * 0.49);

    // Frequency coefficients
    'g1 = tan(ma.PI * fc1 / ma.SR);
    'g = tan(ma.PI * fc234 / ma.SR);
    'G1 = g1 / (1 + g1);
    'G = g / (1 + g);

    // Resonance - caps below self-oscillation threshold (303 style)
    'k = 3.6 * reso * reso;  // squared for more dramatic sweep

    // Feedback with saturation
    'fb = ma.tanh(s4 * 1.5) / 1.5;

    // Input with resonant feedback
    'u = stage_sat(x - k * fb);

    // Four stages with per-stage saturation
    // First pole higher frequency (mismatched)
    's1 = stage_sat(s1 + 2 * G1 * (u - s1));
    's2 = stage_sat(s2 + 2 * G * (s1 - s2));
    's3 = stage_sat(s3 + 2 * G * (s2 - s3));
    's4 = stage_sat(s4 + 2 * G * (s3 - s4));
};

//============================================================
// OUTPUT PROCESSING
//============================================================

// Resonance volume compensation (ladder loses bass/volume at high reso)
res_comp(reso) = 1 + reso * reso * 0.8;

// Cream mode: low shelf boost + soft saturation for warmth
cream_sat(x) = ma.tanh(x * 0.8) / 0.8;
low_shelf(fc, x) = x + (fi.lowpass(1, min(fc * 0.5, 200), x) - x) * 0.4;
cream(fc, en, x) = select2(en, x, low_shelf(fc, x) : cream_sat);

//============================================================
// MONO FILTER CHANNEL
//============================================================

filter_chan(fc, reso, drv, cream_en, x) = x
    : ladder(fc, reso, drv)
    : *(res_comp(reso))
    : cream(fc, cream_en)
    : fi.dcblocker
    : *(output_level);

//============================================================
// PROCESS: 7 inputs → 2 outputs
//   l, r, voct, cutoff_cv, reso_cv, drive_cv, cream_cv → l_out, r_out
//============================================================

process(l, r, voct, cutoff_cv, reso_cv, drive_cv, cream_cv) = l_out, r_out
with {
    // Cutoff: base × 2^(voct + cutoff_cv), clamped to valid range
    fc = voct_to_hz(cutoff_base, voct + cutoff_cv * cv_cutoff_scale) 
         : max(20) : min(18000);
    
    // Resonance: base + CV offset, clamped 0-1
    reso = (resonance_base + reso_cv * cv_reso_scale) : max(0) : min(1);
    
    // Drive: base + CV offset, clamped 0-1
    drv = (drive_base + drive_cv * cv_drive_scale) : max(0) : min(1);
    
    // Cream: panel switch OR CV gate (>0.5 = on)
    cream_en = cream_mode | (cream_cv > 0.5);
    
    // R normalled from L (crude: checks for zero signal)
    r_in = select2(r == 0, r, l);
    
    l_out = filter_chan(fc, reso, drv, cream_en, l);
    r_out = filter_chan(fc, reso, drv, cream_en, r_in);
};

declare name "HCl";
declare version "1.0";
declare description "303-style resonant LP filter";
declare guid "HCl!";

// Input names (0-indexed: input0, input1, etc.)
declare input0 "L Audio";
declare input1 "R Audio";
declare input2 "V/Oct";
declare input3 "Cutoff CV";
declare input4 "Reso CV";
declare input5 "Drive CV";
declare input6 "Cream Gate";

// Output names
declare output0 "L Out";
declare output1 "R Out";
