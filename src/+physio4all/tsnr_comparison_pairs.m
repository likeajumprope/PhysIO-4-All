function pairs = tsnr_comparison_pairs(method)
%TSNR_COMPARISON_PAIRS Define numerator/denominator correction sets by model.
arguments
    method (1,1) string {mustBeMember(method, ["recordings","acompcor","recordings+acompcor"])}
end
pairs = table('Size',[0 3], 'VariableTypes',{'string','string','string'}, ...
    'VariableNames',{'Label','Numerator','Denominator'});
if contains(method, "recordings")
    pairs(end+1,:) = {"RecordingsVsMotion","MotionRecordings","Motion"};
end
if contains(method, "acompcor")
    pairs(end+1,:) = {"ACompCorVsMotion","MotionACompCor","Motion"};
end
if method == "recordings+acompcor"
    pairs(end+1,:) = {"FullVsMotion","Full","Motion"};
    pairs(end+1,:) = {"ACompCorGivenRecordings","Full","MotionRecordings"};
    pairs(end+1,:) = {"RecordingsGivenACompCor","Full","MotionACompCor"};
end
end
