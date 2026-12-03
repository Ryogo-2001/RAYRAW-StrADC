library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_MISC.ALL;
use IEEE.numeric_std.all;

Library xpm;
use xpm.vcomponents.all;

library mylib;
use mylib.defDataBusAbst.all;
use mylib.defDelimiter.all;
use mylib.defADC.all;
use mylib.defLaccp.all;

use mylib.defYaenamiAdc.all;
use mylib.defRayrawStrAdcROV1.all;

entity ODPBlockADC is
  generic(
    kNumInput     : integer:= 32;
    enDEBUG       : boolean := false
  );
  port(
    -- System --
    rst             : in  std_logic;
    rstAdc          : in  std_logic;
    rstAdcCycle     : in  std_logic;
    sysClk          : in  std_logic;
    indepClk        : in  std_logic;
    --userReg         : in  std_logic_vector(kPosHbdUserReg'length-1 downto 0);
    LaccpFineOffset : in signed(kWidthLaccpFineOffset-1 downto 0);

    -- Control registers --
    adcMask         : in  std_logic_vector(kNumInput-1 downto 0);

    enBypassDelay   : in  std_logic;
    enBLSuppressor  : in  std_logic;
    polBLSuppressor : in  std_logic;
    thBLSuppressor  : in  std_logic_vector(kNumAdcBit-1 downto 0);
    baselineBLSuppressor : in  std_logic_vector(kNumAdcBit-1 downto 0);
    applyBlsConfig  : in  std_logic;
    preSamples      : in  unsigned(3 downto 0);
    postSamples     : in  unsigned(3 downto 0);
    sumMode         : in  std_logic;
    pileupLutWe     : in  std_logic;
    pileupLutAddr   : in  std_logic_vector(5 downto 0);
    pileupLutData   : in  PileupLutEntryType;

    -- Data flow control --
    daqOn           : in  std_logic;
    hbfThrottlingOn : in  std_logic;
    triggerGate     : in  std_logic;

    -- heartbeat count for TDC
    hbCount         : in  std_logic_vector(kWidthStrHbc-1 downto 0);

    -- delimiter --
    validDelimiter  : in  std_logic;
    dInDelimiter    : in  std_logic_vector(kWidthData-1 downto 0);

    -- ADC In --
    adcDClkP      : in std_logic_vector(kNumAsicBlock-1 downto 0);  -- ADC DCLK (forwarded fast clock)
    adcDClkN      : in std_logic_vector(kNumAsicBlock-1 downto 0);
    adcDataP      : in std_logic_vector(kNumAsicBlock*kNumAdcCh-1 downto 0); -- ADC DATA
    adcDataN      : in std_logic_vector(kNumAsicBlock*kNumAdcCh-1 downto 0);
    adcFrameP     : in std_logic_vector(kNumAsicBlock-1 downto 0);  -- ADC FRAME
    adcFrameN     : in std_logic_vector(kNumAsicBlock-1 downto 0);

    -- ADC status --
    clrAdcStatus    : in  std_logic;
    adcIsReady      : out std_logic_vector(kNumAsicBlock-1 downto 0);
    adcBitslipErr   : out std_logic_vector(kNumAsicBlock-1 downto 0);
    adcReadReady    : out std_logic_vector(kNumAsicBlock-1 downto 0);
    adcFifoRdCount  : out std_logic_vector(4*kNumAsicBlock-1 downto 0);
    adcClkCount     : out std_logic_vector(16*kNumAsicBlock-1 downto 0);
    adcValidCount   : out std_logic_vector(31 downto 0);
    adcDsTimeout    : out std_logic_vector(kNumInput-1 downto 0);
    adcDsTimeoutCount : out std_logic_vector(31 downto 0);
    adcFramePatt    : out std_logic_vector(kNumAdcBit*kNumAsicBlock-1 downto 0);

    -- Data Out --
    validOut        : out std_logic_vector(kNumInput-1 downto 0);
    dOut            : out DataArrayType(kNumInput-1 downto 0)
    --dOut            : out DataArrayType(kNumInput-1 downto 0)(kWidthData-1 downto 0)

  );
end ODPBlockADC;

architecture RTL of ODPBlockADC is
  attribute mark_debug : boolean;

  -- System --
  signal sync_reset    : std_logic;
  signal bls_srst      : std_logic := '1';
  signal pre_samples   : unsigned(3 downto 0) := to_unsigned(2, 4);
  signal post_samples  : unsigned(3 downto 0) := to_unsigned(4, 4);
  signal sum_mode      : std_logic := '0';
  signal lut_we        : std_logic := '0';
  signal lut_addr      : std_logic_vector(5 downto 0) := (others => '0');
  signal lut_data      : PileupLutEntryType := (others => '0');
  signal daq_off_reset : std_logic;

  -- Signal decralation ---------------------------------------------
  -- ADC unit --
  signal is_ready_asic      : std_logic_vector(kNumAsicBlock-1 downto 0);
  signal bitslip_err_asic   : std_logic_vector(kNumAsicBlock-1 downto 0);
  signal valid_count        : unsigned(31 downto 0) := (others => '0');
  signal ds_timeout         : std_logic_vector(kNumInput-1 downto 0);
  signal ds_timeout_hold    : std_logic_vector(kNumInput-1 downto 0) := (others => '0');
  signal ds_timeout_count   : unsigned(31 downto 0) := (others => '0');

  attribute mark_debug of is_ready_asic      : signal is enDEBUG;
  attribute mark_debug of bitslip_err_asic   : signal is enDEBUG;

  signal valid_adc_data : std_logic_vector(kNumAsicBlock-1 downto 0);
  signal adc_data       : PackedAdcBlockArray;
  type DebugDataType is array (integer range 0 to 31) of std_logic_vector(9 downto 0);
  signal debug_adc_data : DebugDataType;

  signal valid_data     : std_logic;
  signal valid_data_mask : std_logic_vector(kNumInput -1 downto 0);
  signal adc_data_in    : AdcArrayType(kNumInput-1 downto 0)(kWidthPackedAdc-1 downto 0);

  attribute mark_debug of valid_adc_data      : signal is enDEBUG;
  --attribute mark_debug of debug_adc_data      : signal is enDEBUG;
  --attribute mark_debug of adc_data      : signal is enDEBUG;

  -- ADC delay buffer --
  signal valid_data_delay    : std_logic_vector(kNumInput -1 downto 0);
  signal adc_data_delay      : AdcArrayType(kNumInput-1 downto 0)(kWidthPackedAdc-1 downto 0);

  -- SimpleBLSuppressorTop (BL suppression + pileup detection + data selection) --
  signal supptop_validOut     : std_logic_vector(kNumInput -1 downto 0);

  -- Delimiter inserter --
  signal valid_inserter         : std_logic_vector(kNumInput -1 downto 0);
  signal dout_inserter          : DataArrayType(kNumInput-1 downto 0);
  --signal dout_inserter          : DataArrayType(kNumInput-1 downto 0)(kWidthData-1 downto 0);

  function GetDebugFlag(index : integer) return boolean is
  begin
    if(index = 16) then
      return true;
    else
      return false;
    end if;
  end function;

begin
  -- =========================== body ===============================
  daq_off_reset <= not daqOn;

  validOut  <= valid_inserter;
  dOut      <= dout_inserter;

  -- ADCs ---------------------------------------------------------
  u_ADC : entity mylib.RayrawStrAdcRO
    generic map
    (
      kFreqMultiply => 3,
      enDEBUG       => false
    )
    port map
    (
      -- SYSTEM port --
      rst           => rst or rstAdc,
      srstAdcCycle  => rstAdcCycle,
      clkSys        => sysClk,
      clkIdelayRef  => indepClk,
      frameRefPatt  => "1100000000",

      -- Status --
      isReady       => is_ready_asic,
      bitslipErr    => bitslip_err_asic,
      clrStatus     => clrAdcStatus,
      bitslipErrHold=> adcBitslipErr,
      readReady     => adcReadReady,
      fifoRdCount   => adcFifoRdCount,
      clkAdcCount   => adcClkCount,
      adcFramePatt  => adcFramePatt,

      -- Data Out --
      validOut      => valid_adc_data,
      adcDataOut    => adc_data,

      -- ADC In --
      adcDClkP      => adcDClkP ,
      adcDClkN      => adcDClkN ,
      adcDataP      => adcDataP ,
      adcDataN      => adcDataN ,
      adcFrameP     => adcFrameP,
      adcFrameN     => adcFrameN
    );

  valid_data  <= and_reduce(valid_adc_data);

  adcIsReady    <= is_ready_asic;
  adcValidCount <= std_logic_vector(valid_count);
  adcDsTimeout      <= ds_timeout_hold;
  adcDsTimeoutCount <= std_logic_vector(ds_timeout_count);

  u_ds_timeout : process(sysClk)
  begin
    if(sysClk'event and sysClk = '1') then
      if(clrAdcStatus = '1') then
        ds_timeout_hold  <= (others => '0');
        ds_timeout_count <= (others => '0');
      else
        ds_timeout_hold  <= ds_timeout_hold or ds_timeout;
        if(or_reduce(ds_timeout) = '1') then
          ds_timeout_count <= ds_timeout_count + 1;
        end if;
      end if;
    end if;
  end process;

  u_valid_count : process(sysClk)
  begin
    if(sysClk'event and sysClk = '1') then
      if(clrAdcStatus = '1') then
        valid_count <= (others => '0');
      elsif(valid_data = '1') then
        valid_count <= valid_count + 1;
      end if;
    end if;
  end process;

  gen_convdata : for i in 0 to kNumInput-1 generate
  begin
    valid_data_mask(i)  <= valid_data and (not adcMask(i));
    adc_data_in(i)      <= adc_data(i);
    debug_adc_data(i)   <= adc_data(i)(9 downto 0);


  end generate;

  -- ADC delay buffer --------------------------------------------------------
  u_ADCDelayBuffer : entity mylib.ADCDelayBuffer
    generic map(
      kNumInput       => kNumInput,
      kWidthInputData => kWidthPackedAdc,
      enDEBUG         => false
      )
    port map
    (
      -- system --
      clk             => sysClk,
      enBypass        => enBypassDelay,

      -- Data In --
      validIn         => valid_data_mask,
      dIn             => adc_data_in,

      -- Data Out --
      vaildOut        => valid_data_delay,
      dOut            => adc_data_delay
      );

  -- Heartbeat frame definition ------------------------------------------------
  u_bls_config : process(sysClk)
  begin
    if rising_edge(sysClk) then
      bls_srst     <= sync_reset or applyBlsConfig;
      pre_samples  <= preSamples;
      post_samples <= postSamples;
      sum_mode     <= sumMode;
      lut_we       <= pileupLutWe;
      lut_addr     <= pileupLutAddr;
      lut_data     <= pileupLutData;
    end if;
  end process;

  gen_adcdata : for i in 0 to kNumInput-1 generate
  begin
    -- BL suppression + pileup detection + data selection -----------------------
    u_SimpleBLSuppressorTop : entity mylib.SimpleBLSuppressorTop
      generic map(
        kNumSample      => 4,
        kWidthAdcData   => kNumAdcBit,
        kNumFsModeWords => 256,
        kSatValue       => 900,
        kChannel        => i,
        enDEBUG         => GetDebugFlag(i)
      )
      port map(
        -- system --
        srst        => bls_srst,
        clk         => sysClk,
        enUnit      => enBLSuppressor,
        polarityIn  => polBLSuppressor,
        thresholdIn => thBLSuppressor,
        baselineIn  => baselineBLSuppressor,
        preSamplesIn  => pre_samples,
        postSamplesIn => post_samples,
        sumModeIn     => sum_mode,
        lutWe       => lut_we,
        lutAddr     => lut_addr,
        lutData     => lut_data,
        hbCount     => hbCount,

        -- Data In --
        validIn     => valid_data_delay(i),
        dIn         => adc_data_delay(i),

        -- HBD in --
        validDelimiter => validDelimiter,
        dInDelimiter   => dInDelimiter,

        -- Data flow control --
        daqOn           => daqOn,
        hbfThrottlingOn => hbfThrottlingOn,
        triggerGate     => triggerGate,
        signBit         => LaccpFineOffset(LaccpFineOffset'high),
        dsTimeoutOut    => ds_timeout(i),

        -- Data Out --
        validOut    => supptop_validOut(i),
        dOut        => dout_inserter(i)
      );

    valid_inserter(i) <= supptop_validOut(i);

  end generate;

  -- Reset sequence --
  u_reset_gen_sys   : entity mylib.ResetGen
    port map(rst, sysClk, sync_reset);

end RTL;
