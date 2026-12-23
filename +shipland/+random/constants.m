function generator = constants()
%CONSTANTS Parameters of L'Ecuyer's MRG32k3a generator (Operations Research 47(1), 1999).
generator.modulus1 = 4294967087;
generator.modulus2 = 4294944443;
generator.a12 = 1403580;
generator.a13 = 810728;
generator.a21 = 527612;
generator.a23 = 1370589;
generator.normalization = 1 / (generator.modulus1 + 1);
% Each component's transition matrix raised to 2^76, which moves a state ahead by one substream
% (L'Ecuyer, Simard, Chen and Kelton, Operations Research 50(6), 2002). Checked in testRandomStream.
generator.substreamJump1 = [  82758667, 1871391091, 4127413238;
                    3672831523,   69195019, 1871391091;
                    3672091415, 3528743235,   69195019];
generator.substreamJump2 = [1511326704, 3759209742, 1610795712;
                    4292754251, 1511326704, 3889917532;
                    3859662829, 4292754251, 3708466080];
% The same matrices raised to 2^127, which move a state ahead by one stream of 2^51 substreams.
generator.streamJump1 = [2427906178, 3580155704,  949770784;
                  226153695, 1230515664, 3580155704;
                 1988835001,  986791581, 1230515664];
generator.streamJump2 = [1464411153,  277697599, 1610723613;
                   32183930, 1464411153, 1022607788;
                 2824425944,   32183930, 2093834863];
generator.defaultState = 12345 * ones(6, 1);
end
