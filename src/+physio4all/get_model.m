function model = get_model(example, modelID)
%GET_MODEL Load the requested model or the dataset default.

arguments
    example (1,1) struct
    modelID (1,1) string = ""
end

if modelID == ""
    modelID = example.defaultModel;
end

model = physio4all.get_config(example.repoRoot, "model", modelID);
end
