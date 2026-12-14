{...}: {
  flake.homeModules.application-media-easyeffects = {...}: let
    # Одна полоса параметрического EQ.
    band = type: frequency: gain: q: slope: mode: {
      inherit type frequency gain q slope mode;
      mute = false;
      solo = false;
      width = 4.0;
    };
    # Левый и правый каналы идентичны (микрофон моно).
    channel = {
      band0 = band "Hi-pass" 80.0 0.0 0.707 "x2" "RLC (BT)";
      band1 = band "Bell" 250.0 (-2.0) 1.0 "x1" "RLC (MT)";
      band2 = band "Bell" 3200.0 1.5 1.0 "x1" "RLC (MT)";
      band3 = band "Hi-shelf" 9000.0 (-1.5) 0.707 "x1" "RLC (MT)";
    };
    # Хвост цепочки, общий для обоих пресетов: EQ -> компрессор -> лимитер.
    tail = {
      "equalizer#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        mode = "IIR";
        num-bands = 4;
        split-channels = false;
        balance = 0.0;
        pitch-left = 0.0;
        pitch-right = 0.0;
        left = channel;
        right = channel;
      };
      "compressor#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        dry = -80.01;
        wet = 0.0;
        mode = "Downward";
        attack = 20.0;
        release = 200.0;
        release-threshold = -40.0;
        threshold = -20.0;
        ratio = 2.0;
        knee = -6.0;
        makeup = 2.0;
        boost-threshold = -72.0;
        boost-amount = 0.0;
        stereo-split = false;
        sidechain = {
          type = "Feed-forward";
          mode = "RMS";
          source = "Middle";
          stereo-split-source = "Left/Right";
          preamp = 0.0;
          reactivity = 10.0;
          lookahead = 0.0;
        };
        hpf-mode = "Off";
        hpf-frequency = 10.0;
        lpf-mode = "Off";
        lpf-frequency = 20000.0;
        input-to-sidechain = 0.0;
        input-to-link = 0.0;
        sidechain-to-input = 0.0;
        sidechain-to-link = 0.0;
        link-to-input = 0.0;
        link-to-sidechain = 0.0;
      };
      "limiter#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        threshold = -1.5;
        mode = "Herm Wide";
        attack = 2.0;
        release = 5.0;
        lookahead = 2.0;
        alr = false;
        alr-attack = 5.0;
        alr-knee = 0.0;
        alr-release = 50.0;
        dithering = "16bit";
        gain-boost = false;
        oversampling = "None";
        stereo-link = 100.0;
        sidechain-preamp = 0.0;
        sidechain-type = "Internal";
        sidechain-to-input = 0.0;
        sidechain-to-link = 0.0;
        input-to-link = 0.0;
        input-to-sidechain = 0.0;
        link-to-input = 0.0;
        link-to-sidechain = 0.0;
      };
    };
  in {
    services.easyeffects = {
      enable = true;
      extraPresets = {
        # Мягкий пресет: Speex -25 dB, EQ, лёгкий компрессор 2:1, лимитер.
        microphone.input =
          {
            blocklist = [];
            plugins_order = ["speex#0" "equalizer#0" "compressor#0" "limiter#0"];
            "speex#0" = {
              bypass = false;
              input-gain = 0.0;
              output-gain = 0.0;
              enable-denoise = true;
              noise-suppression = -25;
              enable-agc = false;
              enable-dereverb = false;
              vad = {
                enable = false;
                probability-start = 95;
                probability-continue = 90;
              };
            };
          }
          // tail;
        # Альтернатива с RNNoise — сильнее чистит фон, для A/B в GUI.
        microphone-rnnoise.input =
          {
            blocklist = [];
            plugins_order = ["rnnoise#0" "equalizer#0" "compressor#0" "limiter#0"];
            "rnnoise#0" = {
              bypass = false;
              input-gain = 0.0;
              output-gain = 0.0;
              model-name = "";
              use-standard-model = true;
              enable-vad = false;
              vad-thres = 50.0;
              wet = 0.0;
              release = 20.0;
            };
          }
          // tail;
        headphones = {
          output = {
            blocklist = [];
            "equalizer#0" = {
              input-gain = -4.46;
              num-bands = 10;
              left = {
                band0 = {
                  frequency = 105.0;
                  gain = 4.5;
                  mode = "BWC (BT)";
                  q = 0.6666666865348816;
                  type = "Hi-shelf";
                };
                band1 = {
                  frequency = 49.099998474121094;
                  gain = -0.800000011920929;
                  mode = "BWC (BT)";
                  q = 1.6100000143051147;
                  type = "Bell";
                };
                band2 = {
                  frequency = 175.1999969482422;
                  gain = -3.9000000953674316;
                  mode = "BWC (BT)";
                  q = 0.46000000834465027;
                  type = "Bell";
                };
                band3 = {
                  frequency = 693.4000244140625;
                  gain = 2.0999999046325684;
                  mode = "BWC (BT)";
                  q = 1.0399999618530273;
                  type = "Bell";
                };
                band4 = {
                  frequency = 2450.10009765625;
                  gain = 2.200000047683716;
                  mode = "BWC (BT)";
                  q = 0.6600000262260437;
                  type = "Bell";
                };
                band5 = {
                  frequency = 3181.10009765625;
                  gain = -1.0;
                  mode = "BWC (BT)";
                  q = 1.7999999523162842;
                  type = "Bell";
                };
                band6 = {
                  frequency = 4273.89990234375;
                  gain = 4.599999904632568;
                  mode = "BWC (BT)";
                  q = 2.319999933242798;
                  type = "Bell";
                };
                band7 = {
                  frequency = 5124.0;
                  gain = -3.4000000953674316;
                  mode = "BWC (BT)";
                  q = 3.799999952316284;
                  type = "Bell";
                };
                band8 = {
                  frequency = 10000.0;
                  gain = -0.6000000238418579;
                  mode = "BWC (BT)";
                  q = 4.389999866485596;
                  type = "Bell";
                };
                band9 = {
                  frequency = 10000.0;
                  gain = -5.900000095367432;
                  mode = "BWC (BT)";
                  q = 0.6666666865348816;
                  type = "Lo-shelf";
                };
              };
              right = {
                band0 = {
                  frequency = 105.0;
                  gain = 4.5;
                  mode = "BWC (BT)";
                  q = 0.6666666865348816;
                  type = "Hi-shelf";
                };
                band1 = {
                  frequency = 49.099998474121094;
                  gain = -0.800000011920929;
                  mode = "BWC (BT)";
                  q = 1.6100000143051147;
                  type = "Bell";
                };
                band2 = {
                  frequency = 175.1999969482422;
                  gain = -3.9000000953674316;
                  mode = "BWC (BT)";
                  q = 0.46000000834465027;
                  type = "Bell";
                };
                band3 = {
                  frequency = 693.4000244140625;
                  gain = 2.0999999046325684;
                  mode = "BWC (BT)";
                  q = 1.0399999618530273;
                  type = "Bell";
                };
                band4 = {
                  frequency = 2450.10009765625;
                  gain = 2.200000047683716;
                  mode = "BWC (BT)";
                  q = 0.6600000262260437;
                  type = "Bell";
                };
                band5 = {
                  frequency = 3181.10009765625;
                  gain = -1.0;
                  mode = "BWC (BT)";
                  q = 1.7999999523162842;
                  type = "Bell";
                };
                band6 = {
                  frequency = 4273.89990234375;
                  gain = 4.599999904632568;
                  mode = "BWC (BT)";
                  q = 2.319999933242798;
                  type = "Bell";
                };
                band7 = {
                  frequency = 5124.0;
                  gain = -3.4000000953674316;
                  mode = "BWC (BT)";
                  q = 3.799999952316284;
                  type = "Bell";
                };
                band8 = {
                  frequency = 10000.0;
                  gain = -0.6000000238418579;
                  mode = "BWC (BT)";
                  q = 4.389999866485596;
                  type = "Bell";
                };
                band9 = {
                  frequency = 10000.0;
                  gain = -5.900000095367432;
                  mode = "BWC (BT)";
                  q = 0.6666666865348816;
                  type = "Lo-shelf";
                };
              };
            };
            plugins_order = ["equalizer#0"];
          };
        };
      };
    };
  };
}
