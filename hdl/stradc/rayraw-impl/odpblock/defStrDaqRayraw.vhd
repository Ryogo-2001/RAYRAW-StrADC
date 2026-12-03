library ieee, mylib;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use mylib.defBCT.all;

package defStrDaqRayraw is

  -- Local Address --------------------------------------------------------
  constant kTdcMask               : LocalAddressType := x"000"; -- W/R, [31:0], tdc data mask
  constant kAdcMask               : LocalAddressType := x"010"; -- W/R, [31:0], adc data mask

  constant kRegBls                : LocalAddressType := x"020"; -- W/R, [1:0], Register setting for BLS
  constant kWidthBls              : integer:= 8;
  constant kIndexEnBls            : integer:= 0;
  constant kIndexBlsPol           : integer:= 1;

  constant kThBls                 : LocalAddressType := x"030"; -- W/R, [9:0], Threshold setting for BLS
  constant kBaselineBls           : LocalAddressType := x"0E0"; -- W/R, [9:0], Baseline setting for BLS

  constant kEnBypass              : LocalAddressType := x"040"; -- W/R, [1:0], Enable bypass route in ODPBlock
  constant kWidthBypass           : integer:= 8;
  constant kIndexDelay            : integer:= 0;
  constant kIndexParing           : integer:= 1;
  constant kIndexOfsCorr          : integer:= 2;

  constant kTotFilterControl      : LocalAddressType := x"050"; -- W/R, [1:0], TOT Filter control reg
  constant kWidthTotFilterCreg    : integer:= 8;
  constant kIndexTotFilter        : integer:= 0;
  constant kIndexTotZeroThrough   : integer:= 1;
  constant kTotMinTh              : LocalAddressType := x"060"; -- W/R, [15:0], TOT Filter min. th.
  constant kTotMaxTh              : LocalAddressType := x"070"; -- W/R, [15:0], TOT Filter max. th.

  constant kTriggerEmuControl     : LocalAddressType := x"080"; -- W/R, [1:0], Trigger emulation mode
  constant kTrgGateDelay          : LocalAddressType := x"090"; -- W/R, [7:0], Trigger gate delay
  constant kTrgGateWidth          : LocalAddressType := x"0A0"; -- W/R, [31:0], Trigger gate width

  constant kHbfThrottControl      : LocalAddressType := x"0B0"; -- W/R, [3:0], Hbf throttling control

  constant kHbdUserReg            : LocalAddressType := x"0C0"; -- W,   [15:0], Hb 2nd delimiter user data

  constant kSelfRecoveryMode      : LocalAddressType := x"0D0"; -- W/R, [0:0], Activate self recovery mode

  constant kAdcCtrl               : LocalAddressType := x"0F0"; -- W/R, [3:0], ADC receiver control (0: rstAdc, 1: rstAdcCycle, 2: clear status, 3: apply BLS config: pre/post, summary mode)
  constant kIndexRstAdc           : integer:= 0;
  constant kIndexRstAdcCycle      : integer:= 1;
  constant kIndexClrAdcStatus     : integer:= 2;
  constant kIndexApplyBls         : integer:= 3;
  constant kAdcStatus             : LocalAddressType := x"100"; -- R,   [15:0], [3:0] isReady, [7:4] bitslipErr (held), [11:8] readReady
  constant kAdcFifoCount          : LocalAddressType := x"110"; -- R,   [15:0], CDC FIFO rd_data_count, 4 bits per ASIC block
  constant kAdcClkCount           : LocalAddressType := x"120"; -- R,   [63:0], ADC clock monitor, 16 bits per ASIC block
  constant kAdcValidCount         : LocalAddressType := x"130"; -- R,   [31:0], Number of valid ADC words after receiver
  constant kAdcFramePatt          : LocalAddressType := x"140"; -- R,   [39:0], De-serialized FRAME word, 10 bits per ASIC block
  constant kAdcDsTimeout          : LocalAddressType := x"150"; -- R,   [31:0], DataSelector HBD watchdog fired (per channel, held)
  constant kAdcDsTimeoutCount     : LocalAddressType := x"160"; -- R,   [31:0], Number of DataSelector watchdog events
  constant kAdcPrePost            : LocalAddressType := x"170"; -- W/R, [15:0], [3:0] pre-samples (1-15 ADC words), [11:8] post-samples (0-15 words). Applied by kAdcCtrl bit3, read returns the value in use
  constant kAdcLutAddr            : LocalAddressType := x"180"; -- W/R, [5:0], pileup LUT entry (ToT 0-63) for kAdcLutData
  constant kAdcLutData            : LocalAddressType := x"190"; -- W/R, [25:0], [9:0] minADC, [25:16] maxADC of entry kAdcLutAddr. Each byte write updates the entry
  constant kAdcSumMode            : LocalAddressType := x"1A0"; -- W/R, [0], summary event format: 0 = 1 word (0x09), 1 = 2 words (0x09 + 0x0F). Applied by kAdcCtrl bit3, read returns the value in use

  end package defStrDaqRayraw;
