# RAYRAW-StrADC

FPGA firmware for the streaming-readout-type DAQ system.
Sources for RAYRAW-v1 and v2 are located under ./hdl/rayraw-impl/rayraw-v1 (2).

## Vivado version
Vivado 2025.2 is expected.

# INSTALLATION guide
The procedure to generate the Vivado project. You need to complete the following things once after cloning the project.

## Update submodule
You need to update the submodule after cloning.
```
git submodule update --init
```

## Generate .xpr file
Generate the Vivado project from the TCL script. The Vivado project related directories and files are genereted under build directory.
The files in the build_v1(2) directory are not under Git management. You can remove them and re-generate the project anytime.

**For Windows User:**
Launch the for-windows-v1(2).bat in CMD or PowerShell with the argument for the path for vivado.

- for-windows-v1.bat: Generates the Vivado project under the build_v1 dirctory.
- for-windows-v2.bat: Generates the Vivado project under the build_v2 dirctory.

Example
```
[RAYRAW-TRG dir] .\for-windows-v2.bat C:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat
```

**For Linux User:**
Please execute project.tcl by vivado with the batch mode with same arguments written in for-windows.bat.

## Modify gig_ethernet_pcs_pma IP
On AMANEQ, the reference clock frequency for GTX is 156.25 since AMANEQ supports 10GbE.
In order to use the pcs_pma IP core for GbE, the IP setting must be changed.
After cloning the repogitory to your PC, once you need to do the procedure below.
```
[TCL console] set_param project.defaultIPCacheSetting none
[TCL console] set_property IS_MANAGED true [get_files gig_ethernet_pcs_pma.xci]
```
Once reset and generates the output products, and again set IS_MANAGED to false.
```
[TCL console] set_property IS_MANAGED false [get_files gig_ethernet_pcs_pma.xci]
```
Then, change the IP setting. Please CPLL_FBDIV_45 from 5 to 4 in gig_ethernet_pcs_pma_gtwizard_gt.vhd and change gtrefclk period from 8.000 to 6.400 in gig_ethernet_pcs_pma_ooc.xdc.
Finnaly, please update .dcp file from Design Runs. Select gig_ethernet_pcs_pma IP and click the triangle button (Launch Runs).
After updating, please check that the .dcp file date is actually updated.

![image](https://github.com/RyotaroHonda/AMANEQ-Skeleton/assets/41090607/ef80a234-1e09-4c0c-974d-42bb4d387098)

# Bring-up procedure (ADC receiver)
The ADC receiver (`RayrawStrAdcRO`) leaves reset by itself after FPGA configuration.
Its reset is `reset_vio(0) or (not clk_adc_locked) or (not clk_sys_locked) or (not mmcm_cdcm_locked)`,
synchronised to `clk_slow`. `vio_0` `probe_out0` (`reset_vio`) is initialised to 0, so Vivado Hardware Manager is not needed.
Setting `reset_vio` = 1 from Vivado still holds the receiver in reset.

1. Power on. The FPGA boots from the flash memory.
2. Initialise the YAENAMI ADCs (rayraw-control).
3. Check the receiver status: `read_register 192.168.11.101 11000000 2` must return `0x0f0f`
   ([3:0] isReady, [7:4] bitslipErr = 0, [11:8] readReady).
   The bitslip sequence retries automatically until the FRAME pattern is found, so no extra step is expected.
4. If the status is not `0x0f0f`, re-align the receiver with one pulse of `kAdcCtrl` (0x10F0_0000) bit0:
   `write 10f00000 1`, then `write 10f00000 0`.
5. `kAdcClkCount` (0x1120_0000) and `kAdcValidCount` (0x1130_0000) must increase.

`kAdcCtrl` (0x10F0_0000, level type): bit0 rstAdc, bit1 rstAdcCycle, bit2 clear status registers.

# ADC word format
Every ADC word is 64 bits. Bits [57:53] carry the channel number (0-31, `kPosSfhChannel`).
Heartbeat delimiter words (`0x1C`, `0x1E`) are unchanged.

## Waveform (raw) events and full-stream
| Word | [63:58] | [57:53] | [52:40] | [39:0] |
|------|---------|---------|---------|--------|
| Head    | `0x0E` | channel | 0 | event header, [15:0] hbCount of the first word in the window; bit39 = 0 (reserved) |
| Payload | `0x08` | channel | 0 | 4 samples x 10 bit |
| Trail   | `0x0A` | channel | 0 | event trailer, [15:0] hbCount of the last data word |

A raw event (saturated, outside the pileup LUT) is Head, Payload..., Trail.
Full-stream mode (BLS disabled) emits Payload words only, with no Head/Trail.

## Summary events (inside the pileup LUT)
Summary events are no longer Head/Payload/Trail. The 3-word summary format was removed.
A summary event is one `0x09` word (mode 0, default) or a `0x09` word directly followed by a `0x0F` word of the same channel (mode 1),
selected by `kAdcSumMode`. Words of other channels may be interleaved by the merger; pair them by channel.

| Word | [63:58] | [57:53] | [52:48] | [47:32] | [31:0] |
|------|---------|---------|---------|---------|--------|
| ADC Sum | `0x09` | channel | 0 | hbCount (8 ns) of the word in which the signal first crossed the BLS threshold | integral sum(sample - baseline), 32-bit two's complement |

| Word | [63:58] | [57:53] | [52:40] | [39:10] | [9:0] |
|------|---------|---------|---------|---------|-------|
| ADC Sum ToT/Peak | `0x0F` | channel | 0 | ToT (number of samples >= threshold) | peak ADC |

The time is the threshold-crossing word, not the window start, so it does not move when the pre-samples are changed.
It is the raw Head time + pre-samples (in hbCount units of the word spacing).
Bytes per summary event: 8 (mode 0) or 16 (mode 1), instead of 24 before.

| Register | Address | Width | Description |
|----------|---------|-------|-------------|
| `kAdcSumMode` | 0x11A0_0000 | 1 | [0] summary event format: 0 = 1 word (`0x09`), 1 = 2 words (`0x09` + `0x0F`). Default 0. Applied by `kAdcCtrl` bit3 like `kAdcPrePost`. Read returns the value in use. |

```
write_register 192.168.11.101 11a00000 1 1   # 2-word summary
write_register 192.168.11.101 10f00000 8 1   # apply
write_register 192.168.11.101 10f00000 0 1
```

# Run-time BLS settings (pre/post samples)
| Register | Address | Width | Description |
|----------|---------|-------|-------------|
| `kAdcCtrl` bit3 | 0x10F0_0000 | 1 | Apply BLS config (level type). While 1, all 32 `SimpleBLSuppressorTop` are held in sync reset and take the new pre/post values and summary mode (`kAdcSumMode`). Bits 0-2 unchanged. |
| `kAdcPrePost` | 0x1170_0000 | 16 | [3:0] pre-samples (1-15 ADC words), [11:8] post-samples (0-15 words). Default 0x0402. Pre = 0 is clamped to 1. Read returns the value in use (after apply). |

One ADC word = 3 valid samples. A raw event is pre + 1 + post words long (longer while the signal stays above threshold),
and the first sample above threshold is at sample index 3 x pre.
Apply while the DAQ is stopped: the ADC channels send no data and no heartbeat delimiter while the apply bit is 1.

```
write_register 192.168.11.101 11700000 0504 2   # pre 4 words, post 5 words
write_register 192.168.11.101 10f00000 8 1      # apply (holds BLS in reset)
write_register 192.168.11.101 10f00000 0 1
read_register  192.168.11.101 11700000 2        # 0x0504 = value in use
```

# Run-time pileup LUT
| Register | Address | Width | Description |
|----------|---------|-------|-------------|
| `kAdcLutAddr` | 0x1180_0000 | 6 | LUT entry (ToT value 0-63) accessed through `kAdcLutData`. No auto-increment. |
| `kAdcLutData` | 0x1190_0000 | 26 | [9:0] minADC, [25:16] maxADC of entry `kAdcLutAddr`. Each byte write updates the entry immediately (no apply needed); read returns the entry. |

An event with ToT = t is normal (summary only) if minADC(t) <= peak <= maxADC(t), otherwise pileup (raw waveform).
ToT >= 64 is always pileup. minADC > maxADC (e.g. min 1023, max 0) = that ToT is always pileup; (0, 1023) = always normal.
The same LUT is used by all 32 channels. After power-up and after a reset the LUT holds the built-in default table
(entries 1-20 as before, all others (1023, 0)).

```
write_register 192.168.11.101 11800000 5 1          # LUT entry ToT = 5
write_register 192.168.11.101 11900000 02e5029c 4   # max 0x2e5 (741), min 0x29c (668)
read_register  192.168.11.101 11900000 4            # 0x02e5029c
```
