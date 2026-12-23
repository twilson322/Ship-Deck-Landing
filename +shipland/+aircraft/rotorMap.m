function map = rotorMap(parameters)
%ROTORMAP Total thrust and body torques (roll, pitch, yaw) from the four rotor thrusts, ordered
%   front right, rear left, front left, rear right. The first two turn one way and the last two the
%   other.
armOffset = parameters.aircraft.armOffset_m;
yawTorquePerThrust = parameters.aircraft.yawTorquePerThrust_m;
map = [1, 1, 1, 1;
    -armOffset, armOffset, armOffset, -armOffset;
    armOffset, -armOffset, armOffset, -armOffset;
    yawTorquePerThrust, yawTorquePerThrust, -yawTorquePerThrust, -yawTorquePerThrust];
end
