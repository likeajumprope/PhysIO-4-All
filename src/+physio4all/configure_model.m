function example = configure_model(example, model, preproc, glm, assess)
%CONFIGURE_MODEL Combine acquisition metadata with the selected stage recipes.
arguments
    example (1,1) struct
    model (1,1) struct
    preproc (1,1) string = "preproc-001"
    glm (1,1) string = "glm-001"
    assess (1,1) string = "assess-001"
end
example.preprocessing = physio4all.get_config(example.repoRoot, "preproc", preproc);
example.glm = physio4all.get_config(example.repoRoot, "glm", glm);
example.assessment = physio4all.get_config(example.repoRoot, "assess", assess);
if isempty(example.assessment.tsnrContrastNames)
    example.assessment.tsnrContrastNames = model.defaultContrasts;
end
if isfield(example.assessment, 'tsnrComparisonMode') && ...
        example.assessment.tsnrComparisonMode == "motion-and-conditional"
    % Statistical reports remain block F-tests, separate from tSNR ratios.
    if model.physio.method == "recordings"
        example.assessment.tsnrContrastNames = "All Phys";
    elseif model.physio.method == "acompcor"
        example.assessment.tsnrContrastNames = "Noise Rois";
    else
        example.assessment.tsnrContrastNames = ["Recordings","Noise Rois"];
    end
    example.assessment.tsnrComparisons = ...
        physio4all.tsnr_comparison_pairs(model.physio.method);
end
mustBeMember(model.physio.method, ["recordings", "acompcor", "recordings+acompcor"]);
for field = string(fieldnames(model.physio))'
    example.physio.(field) = model.physio.(field);
end
example.modelID = model.id;
end
