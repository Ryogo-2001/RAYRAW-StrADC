library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library mylib;
use mylib.defDataBusAbst.all;
use mylib.defDelimiter.all;

package defADC is
  -- ADC sub-frame ---------------------------------------------------------------------
  constant kWidthAdcSFType  : integer:= 2;
  constant kCTypeSfCAdc     : std_logic_vector(kWidthAdcSFType-1 downto 0):= "00";
  constant kCTypeSfHead     : std_logic_vector(kWidthAdcSFType-1 downto 0):= "01";
  constant kCTypeSfTrail    : std_logic_vector(kWidthAdcSFType-1 downto 0):= "10";
  constant kCTypeSfPayload  : std_logic_vector(kWidthAdcSFType-1 downto 0):= "11";

  -- sub-frame header --
  constant kPosSfhChannel   : std_logic_vector(kPosHbdDataType'low-1 downto kPosHbdDataType'low -5)  := (others => '0');
  constant kPosSfhNsample   : std_logic_vector(kPosSfhChannel'low-1  downto kPosSfhChannel'low  -2)  := (others => '0');
  constant kPosSfhMode      : std_logic_vector(kPosSfhNsample'low-1  downto kPosSfhNsample'low  -2)  := (others => '0');
  constant kPosSfhFsSize    : std_logic_vector(kPosSfhMode'low-1     downto kPosSfhMode'low     -11) := (others => '0');
  constant kPosSfhTime      : std_logic_vector(kPosSfhFsSize'low-1   downto kPosSfhFsSize'low   -29) := (others => '0');

  -- sub-frame trailer --
  constant kPosSftDataSize  : std_logic_vector(kPosHbdDataType'low-1 downto kPosHbdDataType'low -14) := (others => '0');

  -- sub-frame payload --
  constant kPosSfpAdc       : std_logic_vector(kPosSfhChannel'low-1  downto kPosSfhChannel'low  -40) := (others => '0');

  -- ADC summary words --
  constant kDatatypeAdcSum   : std_logic_vector(kWidthDataType-1 downto 0) := "001001"; -- 0x09 ADC summary (time + integral)
  constant kDatatypeAdcSumTP : std_logic_vector(kWidthDataType-1 downto 0) := "001111"; -- 0x0F ADC summary 2nd word (ToT + peak)

  -- Pileup LUT (entry = maxADC * 1024 + minADC, [9:0] minADC, [19:10] maxADC) --
  constant kPileupLutDepth  : integer := 64;
  subtype PileupLutEntryType is std_logic_vector(19 downto 0);
  type PileupLutType is array (0 to kPileupLutDepth-1) of PileupLutEntryType;
  constant kDefaultPileupLut : PileupLutType := (
    1  => std_logic_vector(to_unsigned(544*1024 + 524, 20)),
    2  => std_logic_vector(to_unsigned(546*1024 + 526, 20)),
    3  => std_logic_vector(to_unsigned(549*1024 + 529, 20)),
    4  => std_logic_vector(to_unsigned(544*1024 + 524, 20)),
    5  => std_logic_vector(to_unsigned(551*1024 + 531, 20)),
    6  => std_logic_vector(to_unsigned(551*1024 + 531, 20)),
    7  => std_logic_vector(to_unsigned(552*1024 + 532, 20)),
    8  => std_logic_vector(to_unsigned(559*1024 + 539, 20)),
    9  => std_logic_vector(to_unsigned(564*1024 + 544, 20)),
    10 => std_logic_vector(to_unsigned(574*1024 + 554, 20)),
    11 => std_logic_vector(to_unsigned(597*1024 + 547, 20)),
    12 => std_logic_vector(to_unsigned(604*1024 + 564, 20)),
    13 => std_logic_vector(to_unsigned(631*1024 + 571, 20)),
    14 => std_logic_vector(to_unsigned(651*1024 + 589, 20)),
    15 => std_logic_vector(to_unsigned(693*1024 + 601, 20)),
    16 => std_logic_vector(to_unsigned(739*1024 + 627, 20)),
    17 => std_logic_vector(to_unsigned(800*1024 + 656, 20)),
    18 => std_logic_vector(to_unsigned(870*1024 + 702, 20)),
    19 => std_logic_vector(to_unsigned(928*1024 + 769, 20)),
    20 => std_logic_vector(to_unsigned(916*1024 + 845, 20)),
    others => std_logic_vector(to_unsigned(0*1024 + 1023, 20))
  );

  -- CADC data structure --
--  constant kPosChannel  : std_logic_vector(kPosHbdDataType'low-1 downto kPosHbdDataType'low -5)  := (others => '0');
--  constant kPosADC      : std_logic_vector(kPosChannel'low-1     downto kPosChannel'low     -37) := (others => '0');
--  constant kPosAdcTs   : std_logic_vector(kPosADC'low-1          downto kPosADC'low         -16) := (others => '0');
--
  -- Channel ---------------------------------------------------------------------------
  --constant kWidthChannel    : integer  := kPosChannel'length;

  -- Timestamp -------------------------------------------------------------------------
  --constant kWidthAdcTs      : integer  := kPosAdcTs'length;

end package defADC;
