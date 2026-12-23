function strategies = landingStrategies()
%LANDINGSTRATEGIES The landing strategies the studies compare, each adding one ability.
choose = @(follow, level, predict) struct('followDeck', follow, 'levelOut', level, 'predict', ...
    predict);
strategies.steadyDescent = choose(false, false, false);
strategies.predictOnly = choose(false, false, true);
strategies.follow = choose(true, false, false);
strategies.followLevel = choose(true, true, false);
strategies.complete = choose(true, true, true);
end
