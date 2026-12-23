function map = rotorMap(p)
%ROTORMAP Total thrust and body torques (roll, pitch, yaw) from the four rotor thrusts, ordered front
%   right, rear left, front left, rear right. The first two turn one way and the last two the other.
d = p.aircraft.armOffset_m;
k = p.aircraft.yawTorquePerThrust_m;
map = [1, 1, 1, 1; -d, d, d, -d; d, -d, d, -d; k, k, -k, -k];
end
