function runStudy(studyName)
%RUNSTUDY Runs one named study and saves its results as results/study_<name>.mat. 'sea' the
%   synthesized sea and ship motion against their spectrum, over 100 seeds (about 15 min)
%   'components' record-to-record spread against the number of wave components (about 16 min)
%   'directions' scatter of ship motion between seeds against directions per frequency slice (about
%   6 min) 'prediction' deck-motion prediction error and landing decisions over 20 seas (about 6
%   min) 'navigation' deck estimates from delayed and lost ship packets, over 10 seas (about 6 min)
%   'demo' ship motion and drawn waves for the interactive page (under a minute)
repositoryRoot = fileparts(fileparts(mfilename('fullpath')));
addpath(repositoryRoot);
parameters = shipland.defaultParameters();
shipland.validateParameters(parameters);

switch studyName
    case 'sea'
        study = shipland.analysis.seaStudy(parameters);
    case 'components'
        study = shipland.analysis.componentCountStudy(parameters);
    case 'directions'
        study = shipland.analysis.directionStudy(parameters);
    case 'prediction'
        study = shipland.analysis.predictionStudy(parameters);
    case 'navigation'
        study = shipland.analysis.navigationStudy(parameters);
    case 'landing'
        study = shipland.analysis.landingStudy(parameters);
    case 'seaStates'
        study = shipland.analysis.seaStateStudy(parameters);
    case 'demo'
        demo = shipland.analysis.demoMotion(parameters);
        save(fullfile(repositoryRoot, 'results', 'demo.mat'), 'demo', '-v7');
        return
    otherwise
        error('shipland:unknownStudy', ...
            ['Unknown study ''%s''. Use ''sea'', ''components'', ''directions'', ' ...
            '''prediction'', ''navigation'', ''landing'', ''seaStates'' or ''demo''.'], studyName);
end
save(fullfile(repositoryRoot, 'results', ['study_' studyName '.mat']), 'study', '-v7');
end
