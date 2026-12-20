%% L06_packet_errors.m
% ASTRO 331, Lesson 6 (Telemetry, Tracking, and Command): bit error demo
%
% PURPOSE
%   Send many packets through a noisy link and see (1) how often a packet
%   arrives with at least one wrong bit, and (2) how many of the bad
%   packets a parity bit and a checksum would catch.
%
% MODEL
%   Each packet is N_data bytes of random data. The link flips each bit
%   with probability BER, independently of the other bits.
%
%   Two checks are computed on the data before and after the link:
%     parity   = 1 if the number of 1 bits is odd, 0 if it is even
%     checksum = 255 minus the low byte of the sum of the data bytes
%   A check "catches" a bad packet if its value after the link is different
%   from its value before the link. (To keep the code short, the checks
%   themselves are assumed to arrive without errors.)
%
%   Packet error rate from the lesson:
%     PER = 1 - (1 - BER)^N_pkt        N_pkt = bits in the packet
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again.
%   Try BER = 1e-3, and try a longer or a shorter packet.

clear; clc; close all;

%% SECTION 1: Inputs
N_data    = 128;        % data bytes in each packet
BER       = 1e-4;       % bit error rate of the link (unitless)
N_packets = 20000;      % number of packets to send

%% SECTION 2: Set up
N_pkt   = 8*N_data;                  % bits in each packet
weights = [128 64 32 16 8 4 2 1]';   % turns a row of 8 bits into a byte value

n_bad           = 0;    % packets that arrived with at least one wrong bit
n_parity_caught = 0;    % bad packets that the parity bit caught
n_sum_caught    = 0;    % bad packets that the checksum caught

%% SECTION 3: Send the packets, one at a time
for k = 1:N_packets

    % --- Transmitter: random data, one row per byte, one column per bit
    tx_bits = double(rand(N_data, 8) < 0.5);

    % --- Link: flip each bit with probability BER
    flips   = rand(N_data, 8) < BER;       % 1 where a bit will be flipped
    rx_bits = double(xor(tx_bits, flips)); % the bits that arrive

    % --- The two checks, before the link (tx) and after it (rx)
    tx_parity = mod(sum(tx_bits(:)), 2);
    rx_parity = mod(sum(rx_bits(:)), 2);

    tx_bytes  = tx_bits*weights;           % byte values, 0 to 255
    rx_bytes  = rx_bits*weights;
    tx_sum    = 255 - mod(sum(tx_bytes), 256);
    rx_sum    = 255 - mod(sum(rx_bytes), 256);

    % --- Count what happened to this packet
    if any(flips(:))                       % at least one bit was flipped
        n_bad = n_bad + 1;
        if rx_parity ~= tx_parity
            n_parity_caught = n_parity_caught + 1;
        end
        if rx_sum ~= tx_sum
            n_sum_caught = n_sum_caught + 1;
        end
    end
end

%% SECTION 4: Results
PER_sim     = n_bad/N_packets;             % measured packet error rate
PER_formula = 1 - (1 - BER)^N_pkt;         % packet error rate from the lesson

fprintf('Packet length:              %d bits\n', N_pkt);
fprintf('Bit error rate:             %.0e\n', BER);
fprintf('Packets sent:               %d\n', N_packets);
fprintf('Packets with an error:      %d\n', n_bad);
fprintf('PER, simulated:             %.4f\n', PER_sim);
fprintf('PER, formula:               %.4f\n', PER_formula);
fprintf('Caught by the parity bit:   %d of %d bad packets (%.1f%%)\n', ...
        n_parity_caught, n_bad, 100*n_parity_caught/n_bad);
fprintf('Caught by the checksum:     %d of %d bad packets (%.1f%%)\n', ...
        n_sum_caught, n_bad, 100*n_sum_caught/n_bad);

%% SECTION 5: Plot the formula, and mark the simulated point
N_axis = round(logspace(1.5, 5, 100));     % packet lengths to plot (bits)
figure;
loglog(N_axis, 1 - (1 - BER).^N_axis, 'b-', 'LineWidth', 1.5); hold on;
loglog(N_pkt, PER_sim, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r');
grid on;
xlabel('Packet length N_{pkt} (bits)');
ylabel('Packet error rate, PER');
title(sprintf('Packet Error Rate vs. Packet Length (BER = %.0e)', BER));
legend('Formula', 'Simulation', 'Location', 'southeast');
