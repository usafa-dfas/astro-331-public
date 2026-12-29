%% L15_reliability.m
% ASTRO 331, Lesson 15: Reliability, Fault Management & Risk
%
% Predicts the reliability of a satellite from its reliability block
% diagram: the chance that it still works at the end of its mission.
%
%   units      -->  blocks              -->  system
%   (MTBF,          (how many installed,     (the blocks
%    mission life)   how many needed)         in series)
%
% Each BLOCK holds one kind of unit. A block works while at least "k" of
% its "n" installed units work:
%   n = 1, k = 1    one unit, no spare
%   n = 2, k = 1    two units in parallel (one is a spare)
%   n = 4, k = 3    four reaction wheels, three needed
% The satellite needs every block, so the blocks are in series.
%
% The script does six things:
%   1. Unit reliability from the MTBF and the mission life (slide 7).
%   2. Block reliability: series, parallel, k out of n (slides 8-10).
%   3. System reliability, and the weakest block (slides 8, 22-25).
%   4. Options: adds one unit to each block in turn to see where a spare
%      helps the most (slides 11, 22-25).
%   5. Allocation: the reliability each block needs if all blocks get an
%      equal share of the requirement (slide 13).
%   6. Monte Carlo (slide 20): (a) flies the mission many times, drawing a
%      failure time for every unit, to check the equations; (b) repeats
%      the prediction with uncertain MTBFs to see how sure the number is.
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
L_yr  = 3;           % mission life (yr)
R_req = 0.75;        % required reliability at the end of the mission (unitless)

% One row for each block of the reliability block diagram.
%   MTBF = mean time between failures of ONE unit (h)
%   n    = number of units installed (unitless)
%   k    = number of units the satellite needs (unitless)
name = {'Flight computer', 'Radio', 'Power electronics', 'Camera', ...
        'Reaction wheels', 'Star trackers'};
MTBF = [ 500000   250000   600000   300000   150000   200000 ];
n    = [      1        1        1        1        4        2 ];
k    = [      1        1        1        1        3        1 ];

% Monte Carlo
N    = 100000;       % number of trials (unitless)
f_lo = 0.32;         % a unit's real MTBF may be this low, as a multiple
f_hi = 3.2;          % of the value above, or this high (unitless)

%% SECTION 2: Reliability of one unit
t      = L_yr*8766;          % mission life (h); a year is 8766 h
lambda = 1./MTBF;            % failure rate of each unit (failures per hour)
R_unit = exp(-lambda*t);     % reliability of one unit at time t (unitless)
nb     = length(MTBF);       % number of blocks

%% SECTION 3: Reliability of each block (k out of n)
% Add the chances of every case that leaves enough units working:
% exactly k work, exactly k+1 work, ... up to all n.
% nchoosek(n,i) counts the ways to pick which i units still work.
R_block = zeros(1, nb);
for b = 1:nb
    for i = k(b):n(b)
        R_block(b) = R_block(b) + nchoosek(n(b), i) * R_unit(b)^i * (1 - R_unit(b))^(n(b) - i);
    end
end

%% SECTION 4: Reliability of the system (blocks in series)
R_sys = prod(R_block);               % every block must work (unitless)
[R_low, b_low] = min(R_block);       % the weakest block

fprintf('RELIABILITY AT %.0f YEARS (%.0f h)\n', L_yr, t);
fprintf('  %-18s %9s %3s %3s %8s %8s\n', 'Block', 'MTBF (h)', 'n', 'k', 'R unit', 'R block');
for b = 1:nb
    fprintf('  %-18s %9.0f %3d %3d %8.4f %8.4f\n', name{b}, MTBF(b), n(b), k(b), R_unit(b), R_block(b));
end
fprintf('  System (all blocks in series):  %.4f   (required: %.2f)\n', R_sys, R_req);
fprintf('  Weakest block: %s (%.4f)\n\n', name{b_low}, R_low);

%% SECTION 5: Options: one more unit in each block, one block at a time
% A spare helps the most where the block is weak. For each block: install
% one more unit (n + 1), keep the number needed (k), and find the system
% reliability again.
fprintf('ONE MORE UNIT IN ONE BLOCK\n');
R_opt = zeros(1, nb);
for b = 1:nb
    R_new = 0;
    for i = k(b):(n(b) + 1)
        R_new = R_new + nchoosek(n(b) + 1, i) * R_unit(b)^i * (1 - R_unit(b))^(n(b) + 1 - i);
    end
    R_opt(b) = R_sys / R_block(b) * R_new;     % swap the old block for the new one
    fprintf('  %-18s block %.4f -> %.4f   system %.4f\n', name{b}, R_block(b), R_new, R_opt(b));
end
fprintf('\n');

%% SECTION 6: Allocation: an equal share of the requirement for each block
% If every block has the same reliability, each one needs the nb-th root
% of the requirement. For a block of one unit, that sets the unit's MTBF.
R_alloc    = R_req^(1/nb);           % reliability each block needs (unitless)
MTBF_alloc = -t/log(R_alloc);        % MTBF of a single unit that meets it (h)

fprintf('ALLOCATION (equal shares)\n');
fprintf('  Each of the %d blocks needs:           %.4f\n', nb, R_alloc);
fprintf('  A single unit meets that with an MTBF of %.0f h\n\n', MTBF_alloc);

%% SECTION 7: Monte Carlo (a): fly the mission N times
% Each trial draws a failure time for every unit. With a steady failure
% rate, a failure time is  -MTBF*log(u)  where u is spread evenly from 0
% to 1. rand() gives those numbers, so the answers change a little from
% run to run.
%
% A block with n units that needs k of them dies at its (n-k+1)th failure:
% four wheels with three needed die at the second failure.
% The satellite dies when its first block dies.
t_block = zeros(N, nb);
for b = 1:nb
    t_unit = -MTBF(b)*log(rand(N, n(b)));        % failure time of every unit (h)
    t_unit = sort(t_unit, 2);                    % each row: earliest failure first
    t_block(:, b) = t_unit(:, n(b) - k(b) + 1);  % the failure that kills the block (h)
end
[t_life, b_first] = min(t_block, [], 2);         % life of the satellite (h), and the block that ended it

R_mc   = mean(t_life > t);                       % fraction of trials still working at t
s_life = sort(t_life);

fprintf('MONTE CARLO (a): %d missions\n', N);
fprintf('  Still working at %.0f years: %.4f   (equations: %.4f)\n', L_yr, R_mc, R_sys);
fprintf('  Median life: %.1f yr\n', s_life(round(0.50*N))/8766);
fprintf('  The block that fails first:\n');
for b = 1:nb
    fprintf('    %-18s %5.1f%% of trials\n', name{b}, 100*mean(b_first == b));
end
fprintf('\n');

%% SECTION 8: Monte Carlo (b): how sure is the number?
% An MTBF is an estimate. Here each unit's real MTBF is somewhere between
% f_lo and f_hi times the value in Section 1 (even odds of being above or
% below it). Each trial draws the six MTBFs and repeats Sections 2 to 4.
R_trial = ones(N, 1);
for b = 1:nb
    f    = f_lo * (f_hi/f_lo).^rand(N, 1);       % multiplier on this block's MTBF (unitless)
    R_u  = exp(-t./(MTBF(b)*f));                 % unit reliability in each trial
    R_b  = zeros(N, 1);
    for i = k(b):n(b)
        R_b = R_b + nchoosek(n(b), i) * R_u.^i .* (1 - R_u).^(n(b) - i);
    end
    R_trial = R_trial .* R_b;                    % blocks in series
end
s_R    = sort(R_trial);
p_meet = 100*mean(R_trial >= R_req);             % percent of trials that meet the requirement

fprintf('MONTE CARLO (b): uncertain MTBFs (%.2f to %.1f times the estimate)\n', f_lo, f_hi);
fprintf('  Predicted reliability: 5th percentile %.3f, median %.3f, 95th percentile %.3f\n', ...
        s_R(round(0.05*N)), s_R(round(0.50*N)), s_R(round(0.95*N)));
fprintf('  Trials that meet the requirement of %.2f: %.1f%%\n', R_req, p_meet);

%% SECTION 9: Plots
% Figure 1: reliability against time. The line is from the equations; the
% circles are the fraction of Monte Carlo missions still working.
yr = 0:0.1:10;                                   % years
R_curve = ones(size(yr));
for b = 1:nb
    R_u = exp(-yr*8766/MTBF(b));
    R_b = zeros(size(yr));
    for i = k(b):n(b)
        R_b = R_b + nchoosek(n(b), i) * R_u.^i .* (1 - R_u).^(n(b) - i);
    end
    R_curve = R_curve .* R_b;
end
yr_mc = 0:1:10;
R_mc_curve = zeros(size(yr_mc));
for j = 1:length(yr_mc)
    R_mc_curve(j) = mean(t_life > yr_mc(j)*8766);
end

figure(1);
plot(yr, R_curve, 'b-', 'LineWidth', 2); hold on;
plot(yr_mc, R_mc_curve, 'ko', 'MarkerSize', 7);
plot([0 10], [R_req R_req], 'r--', 'LineWidth', 1.5);
plot([L_yr L_yr], [0 1], 'k:', 'LineWidth', 1.5);
xlabel('Time in orbit (yr)'); ylabel('Reliability of the system (unitless)');
legend('Equations', 'Monte Carlo missions', 'Required', 'Mission life');
title('System Reliability vs. Time'); grid on;

% Figure 2: the spread of the prediction when the MTBFs are uncertain
figure(2);
[counts, centers] = hist(R_trial, 60);
bar(centers, 100*counts/N, 1); hold on;
plot([R_req R_req], [0 1.05*max(100*counts/N)], 'r-', 'LineWidth', 2);
xlabel('Predicted reliability at the end of the mission (unitless)'); ylabel('Percent of trials');
title('Monte Carlo: Reliability with Uncertain MTBFs'); grid on;
