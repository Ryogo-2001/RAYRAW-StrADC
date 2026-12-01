-- File: pileupDetector.vhd
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_MISC.ALL;
use IEEE.NUMERIC_STD.ALL;

library mylib;
use mylib.defDataBusAbst.all;
use mylib.defADC.all;

entity pileupDetector is
  generic (
    kWidthAdcData : integer := 10;
    kWidthToT     : integer := 32;
    -- LUT
    kLutDepth     : integer range 1 to kPileupLutDepth := kPileupLutDepth
  );
  port (
    clk           : in  std_logic;
    srst          : in  std_logic;

    -- LUT write --
    lutWe         : in  std_logic := '0';
    lutAddr       : in  std_logic_vector(5 downto 0) := (others => '0');
    lutData       : in  PileupLutEntryType := (others => '0');

    -- Data In (PulseHeight,ToT) --
    validIn       : in  std_logic;
    peakIn        : in  std_logic_vector(kWidthAdcData-1 downto 0);
    totIn         : in  std_logic_vector(kWidthToT-1 downto 0);

    -- Data Out --
    validOut      : out std_logic;
    isPileup      : out std_logic
  );
end pileupDetector;

-- LUT
architecture Behavioral of pileupDetector is

  -- ToT => (minADC [9:0], maxADC [19:10]), distributed RAM
  signal pileup_lut : PileupLutType := kDefaultPileupLut;

  signal lut_entry  : PileupLutEntryType;
  signal tot_over   : std_logic;

begin

  u_lut_write : process(clk)
  begin
    if rising_edge(clk) then
      if lutWe = '1' then
        pileup_lut(to_integer(unsigned(lutAddr))) <= lutData;
      end if;
    end if;
  end process;

  lut_entry <= pileup_lut(to_integer(unsigned(totIn(5 downto 0))));
  tot_over  <= '1' when or_reduce(totIn(kWidthToT-1 downto 6)) = '1' or
                        to_integer(unsigned(totIn(5 downto 0))) >= kLutDepth else '0';

  u_judge : process(clk)
  begin
    if rising_edge(clk) then
      if srst = '1' then
        validOut <= '0';
        isPileup <= '0';
      else
        validOut <= '0';

        if validIn = '1' then
          validOut <= '1';

          if tot_over = '1' then
            isPileup <= '1';
          elsif unsigned(peakIn) >= unsigned(lut_entry(9 downto 0)) and
                unsigned(peakIn) <= unsigned(lut_entry(19 downto 10)) then
            isPileup <= '0'; -- normal pulse
          else
            isPileup <= '1'; -- Pile-up pulse
          end if;

        end if;
      end if;
    end if;
  end process;

end Behavioral;
