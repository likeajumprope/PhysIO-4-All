function model = get_model(example, modelID)
%GET_MODEL Return a model configuration for an example dataset.

arguments
    example (1,1) struct
    modelID {mustBeTextScalar}
end

modelID = lower(string(modelID));
if isempty(regexp(modelID, "^model-[0-9]{3}$", "once"))
    error("physio4all:InvalidModelID", ...
        "Model IDs must use the form 'model-001'.");
end

model = physio4all.get_config(example.repoRoot, "model", modelID);
end
