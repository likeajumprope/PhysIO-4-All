classdef physio4allPipelineTest < matlab.unittest.TestCase
    %PHYSIO4ALLPIPELINETEST Tests for the public PhysIO-4-All interfaces.

    properties (SetAccess = private)
        RepoRoot
    end

    methods (TestClassSetup)
        function addRepositoryPaths(testCase)
            testCase.RepoRoot = fileparts(fileparts(mfilename("fullpath")));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                testCase.RepoRoot));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(testCase.RepoRoot, "src")));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(testCase.RepoRoot, "external", "spm")));
        end
    end

    methods (Test)
        function testDummyVolumeWindowCopiesCorrectFrames(testCase)
            fixture = testCase.createDatasetFixture();
            run = physio4all.resolve_files(fixture.Example,"sub-46",1,fixture.DataRoot);
            input = repmat(reshape(single([10 20 30]),1,1,1,3),[2 2 4 1]);
            niftiwrite(input,run.boldFile);
            destination = fullfile(fixture.Root,'selected.nii');
            run.nVolumes = 2;
            physio4all.copy_bold_window(run,destination,2);
            testCase.verifyEqual(niftiread(destination),input(:,:,:,2:3));
            testCase.verifyEqual(niftiread(run.boldFile),input);
            testCase.verifyError(@() physio4all.copy_bold_window(run,destination,3), ...
                'physio4all:InvalidVolumeWindow');
        end

        function testDummyVolumeAliasRejectsConflictingCounts(testCase)
            testCase.verifyError(@() physio4all_run("fastfmri", ...
                QuickCheck=true,DummyVolumes=62,QuickCheckDummyVolumes=14,EnableDiary=false), ...
                'physio4all:ConflictingDummyVolumes');
            testCase.verifyError(@() physio4all_run("fastfmri", ...
                QuickCheck=false,QuickCheckDummyVolumes=62,Stages="preprocess",EnableDiary=false), ...
                'physio4all:QuickCheckDummyVolumes');
        end

        function testDummyVolumesSelectFullAndQuickWindows(testCase)
            source = struct('fullNVolumes',2247,'repetitionTime',.227);
            full = physio4all.select_volume_window(source,62);
            quick = physio4all.select_volume_window(source,62,QuickCheck=true);
            zero = physio4all.select_volume_window(source);
            remainder = physio4all.select_volume_window(source,2200,QuickCheck=true);
            testCase.verifyEqual([full.firstVolume full.lastVolume full.nVolumes],[63 2247 2185]);
            testCase.verifyEqual([quick.firstVolume quick.lastVolume quick.nVolumes],[63 162 100]);
            testCase.verifyEqual([zero.firstVolume zero.lastVolume zero.nVolumes],[1 2247 2247]);
            testCase.verifyEqual(remainder.nVolumes,47);
            testCase.verifyEqual(full.scanStartOffsetSeconds,14.074,AbsTol=1e-12);
            testCase.verifyError(@() physio4all.select_volume_window(source,2247), ...
                'physio4all:NoRetainedVolumes');
        end

        function testBidsWindowUsesOffsetWithModelsStillEnabled(testCase)
            [batch,run] = testCase.createWindowBatch();
            batch.log_files.vendor = 'BIDS';
            batch.log_files.relative_start_acquisition = 2;
            writelines(jsonencode(struct('StartTime',-5, ...
                'Columns',{{'cardiac','respiratory'}})),run.scanTimingFile);
            selected = physio4all.configure_physio_window(batch,run);
            testCase.verifyEqual(selected.log_files.relative_start_acquisition,3.25);
            testCase.verifyEqual(selected.log_files.align_scan,'first');
            testCase.verifyTrue(isfield(selected.scan_timing.sync,'nominal'));
            testCase.verifyEqual(selected.scan_timing.sqpar.Nscans,2);
            testCase.verifyEqual(selected.scan_timing.sqpar.Nprep,0);
            testCase.verifyEqual(selected.scan_timing.sqpar.Ndummies,0);
            testCase.verifyEqual(selected.model,batch.model);
        end

        function testTicsWindowSelectsEventsWithoutClockShift(testCase)
            [batch,run] = testCase.createWindowBatch();
            writelines("NumVolumes = 5",run.scanTimingFile);
            selected = physio4all.configure_physio_window(batch,run);
            % Two extra logged volumes precede the source run; discard one more.
            testCase.verifyEqual(selected.scan_timing.sqpar.Nprep,3);
            testCase.verifyEqual(selected.scan_timing.sqpar.Nscans,2);
            testCase.verifyEqual(selected.scan_timing.sqpar.Ndummies,0);
            testCase.verifyEqual(selected.log_files,batch.log_files);
            testCase.verifyEqual(selected.model,batch.model);
            testCase.verifyEqual(selected.scan_timing.sync,batch.scan_timing.sync);
        end

        function testBidsTriggersUsePhysioDummyEvents(testCase)
            [batch,run] = testCase.createWindowBatch();
            batch.log_files.vendor = 'BIDS';
            writelines(jsonencode(struct('Columns',{{'cardiac','respiratory','trigger'}})), ...
                run.scanTimingFile);
            selected = physio4all.configure_physio_window(batch,run);
            testCase.verifyEqual(selected.scan_timing.sqpar.Ndummies,1);
            testCase.verifyEqual(selected.scan_timing.sqpar.Nprep,0);
            testCase.verifyEqual(selected.log_files.relative_start_acquisition,0);
            testCase.verifyEqual(selected.scan_timing.sync,batch.scan_timing.sync);
        end

        function testFullAcquisitionKeepsExistingPhysioTiming(testCase)
            [batch,run] = testCase.createWindowBatch();
            run = physio4all.select_volume_window(run,0);
            testCase.verifyEqual(physio4all.configure_physio_window(batch,run),batch);
        end

        function testTicsWindowRejectsMissingVolumeMetadata(testCase)
            [batch,run] = testCase.createWindowBatch();
            testCase.verifyError(@() physio4all.configure_physio_window(batch,run), ...
                'physio4all:ScanTimingVolumeCount');
        end

        function testGlmMemorySettingsAreScoped(testCase)
            config = physio4all.get_config(testCase.RepoRoot,"glm","glm-001");
            previousMax = spm_get_defaults('stats.maxmem');
            previousResiduals = spm_get_defaults('stats.resmem');
            restore = physio4all.configure_glm_memory(config.runtime);
            testCase.verifyEqual(spm_get_defaults('stats.maxmem'),2^32);
            testCase.verifyTrue(spm_get_defaults('stats.resmem'));
            clear restore
            testCase.verifyEqual(spm_get_defaults('stats.maxmem'),previousMax);
            testCase.verifyEqual(spm_get_defaults('stats.resmem'),previousResiduals);
        end

        function testSegmentationPrefersT1AndFallsBackToRunMean(testCase)
            % A dataset without anatomy must use the unsmoothed run mean.
            fixture = testCase.createDatasetFixture();
            example = fixture.Example;
            run = physio4all.resolve_files(example, "sub-46", 1, fixture.DataRoot);
            images = struct(meanBoldFile="mean.nii", glmBoldFile="smoothed.nii");
            testCase.verifyEqual(physio4all.select_anatomy_source(run, images), ...
                images.meanBoldFile);

            mkdir(fullfile(run.subjectRoot, "anat"));
            t1 = fullfile(run.subjectRoot, "anat", "sub-46_T1w.nii");
            niftiwrite(ones(3,3,3,'single'), t1);
            run = physio4all.resolve_files(example, "sub-46", 1, fixture.DataRoot);
            testCase.verifyEqual(physio4all.select_anatomy_source(run, images), t1);
            testCase.verifyEqual(physio4all.select_anatomy_source(run, images, "meanBOLD"), ...
                images.meanBoldFile);
        end

        function testOverwriteBoundaryStopsAtRequestedStage(testCase)
            % A GLM-only request reuses preprocessing, can force regressors
            % and the fit together, and never schedules assessment.
            resume = physio4all.plan_stages("fit_glm", "none");
            forced = physio4all.plan_stages("fit_glm", "compute_physio");
            fromStart = physio4all.plan_stages("fit_glm", "all");
            testCase.verifyEqual(resume.required, logical([1 1 1 0]));
            testCase.verifyEqual(resume.overwrite, false(1,4));
            testCase.verifyEqual(forced.overwrite, logical([0 1 1 0]));
            testCase.verifyEqual(fromStart.overwrite, resume.required);
            testCase.verifyError(@() physio4all.plan_stages( ...
                "fit_glm", "assess_physio"), ...
                'physio4all:OverwriteOutsideStages');
        end

        function testNamedStageReuse(testCase)
            % A stable ID may reuse its own recipe. Changing a setting needs
            % an explicit overwrite, while replaced inputs invalidate the fit.
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            stage = @(recipe,input,force) physio4all.run_stage(folder.Folder, ...
                struct(kernel=recipe), struct(input=input), force, @(rebuild) rebuild);
            testCase.verifyTrue(stage(3, 1, false));
            testCase.verifyFalse(stage(3, 1, false));
            testCase.verifyTrue(stage(3, 2, false));
            testCase.verifyError(@() stage(6, 2, false), 'physio4all:StageConfigMismatch');
            testCase.verifyTrue(stage(6, 2, true));
            testCase.verifyFalse(stage(6, 2, false));
        end

        function testStandardSpaceExportSamplesTheCorrectSourceVoxel(testCase)
            % A known signed ramp makes a reversed or twice-applied rigid
            % transform observable in the exported intensities. The binary
            % mask crosses the same edge with nearest-neighbour sampling.
            folder = string(tempname);
            mkdir(folder);
            testCase.addTeardown(@() rmdir(folder, 's'));
            [x, y, z] = ndgrid(1:7, 1:7, 1:7);
            displayFrame = [0 -1 0 10; 1 0 0 -2; 0 0 1 0; 0 0 0 1];
            anatomy.boldToDisplay = displayFrame;
            anatomy.sourceToBold = eye(4);
            anatomy.sourceToBold(1,4) = 1;
            anatomy.sourceType = "T1w";
            anatomy.segmentationFile = fullfile(folder, "T1w_seg8.mat");
            anatomy.transformFile = fullfile(folder, "registration.mat");
            save(anatomy.segmentationFile, "anatomy");
            save(anatomy.transformFile, "displayFrame");
            field = nifti;
            field.dat = file_array(char(fullfile(folder, "y_T1w.nii")), ...
                [7 7 7 1 3], 'float32');
            field.mat = eye(4);
            field.mat0 = eye(4);
            create(field);
            field.dat(:,:,:,:,:) = reshape(cat(4, x+0.25, y, z), [7 7 7 1 3]);

            volume = struct('fname',char(fullfile(folder,"con_0001.nii")), ...
                'dim',[7 7 7], 'mat',displayFrame, 'dt',[16 0], 'pinfo',[1;0;0]);
            spm_write_vol(volume, x-4);
            volume.fname = char(fullfile(folder,"mask.nii"));
            spm_write_vol(volume, double(x>=4));
            SPM.xCon = struct('name', 'ramp', 'STAT', 'T', ...
                'Vcon', struct('fname', 'con_0001.nii'), 'Vspm', []);
            glm = struct(outputFolder=folder, spmFile=fullfile(folder,"SPM.mat"));
            save(glm.spmFile, "SPM");

            result = physio4all.normalize_maps(anatomy, glm, struct(), false, folder);
            effect = spm_read_vols(spm_vol(char(result.effectFiles)));
            mask = spm_read_vols(spm_vol(char(result.maskFile)));
            % x=2:4 maps to x+0.25+1 in BOLD, where the signal is x-4.
            testCase.verifyEqual(effect(2:4,3,3), [-0.75;0.25;1.25], AbsTol=1e-5);
            testCase.verifyEqual(mask(2:4,3,3), [0;1;1], AbsTol=1e-6);
        end

        function testSetupAddsNamespaceParentOnly(testCase)
            physio4all_setup();
            pathEntries = string(strsplit(path, pathsep));
            sourceFolder = string(fullfile(testCase.RepoRoot, "src"));
            namespaceFolder = fullfile(sourceFolder, "+physio4all");

            testCase.verifyTrue(any(pathEntries == sourceFolder));
            testCase.verifyFalse(any(pathEntries == namespaceFolder));
            testCase.verifyEqual(which("physio4all.run"), ...
                char(fullfile(namespaceFolder, "run.m")));
            testCase.verifyEqual(which("tapas_physio_new"), ...
                char(fullfile(testCase.RepoRoot, "external", "PhysIO", ...
                "tapas_physio_new.m")));
        end

        function testResolveFilesReadsMetadata(testCase)
            fixture = testCase.createDatasetFixture();
            example = fixture.Example;
            example.physio = rmfield(example.physio, "nSlices");

            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);

            testCase.verifyEqual(runInfo.nVolumes, 3);
            testCase.verifyEqual(runInfo.repetitionTime, 1.25, AbsTol=1e-12);
            testCase.verifyEqual(runInfo.nSlices, 4);
            testCase.verifyEqual(runInfo.nSliceEvents, 2);
            testCase.verifyEqual(runInfo.onsetSlice, 2);
            testCase.verifyEqual(runInfo.physioNSlices, 2);
            testCase.verifyEqual(runInfo.physioOnsetSlice, 1);
            testCase.verifyEqual(runInfo.multibandFactor, 2);
        end

        function testBrainhackExampleUsesPhysioSliceWorkaround(testCase)
            fixture = testCase.createDatasetFixture();
            example = fixture.Example;

            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);

            testCase.verifyEqual(example.physio.nSlices, 28);
            testCase.verifyEqual(runInfo.physioNSlices, 28);
            testCase.verifyEqual(runInfo.physioOnsetSlice, 14);
        end

        function testOpenNeuroDs004645ExampleConfiguration(testCase)
            example = physio4all.get_example("fastfmri");

            testCase.verifyEqual(example.id, ...
                "openneuro_ds004645_fastfmri");
            testCase.verifyEqual(example.source, "OpenNeuro");
            testCase.verifyEqual(example.accession, "ds004645");
            testCase.verifyEqual(example.aliases, "fastfmri");
            testCase.verifyEqual(example.defaultSubject, "sub-01");
            testCase.verifyEqual(example.availableRuns, 1:2);
            testCase.verifyEqual(example.dataRelativePath, ...
                string(fullfile("openneuro", "ds004645")));
            testCase.verifyEqual(example.files.physioFolder, "func");
            testCase.verifyEqual(example.physio.vendor, "BIDS");
            testCase.verifyEqual(example.physio.multibandFactor, 3);
        end

        function testDatasetMnemonicsResolveToCanonicalIDs(testCase)
            testCase.verifyEqual( ...
                physio4all_resolve_example_id("fastfmri"), ...
                "openneuro_ds004645_fastfmri");
            testCase.verifyEqual( ...
                physio4all_resolve_example_id("brainhack23"), ...
                "openneuro_ds004808_brainhack23");
            testCase.verifyEqual( ...
                physio4all_resolve_example_id("BRAINSTEMFMRI"), ...
                "openneuro_ds004808_brainhack23");
            testCase.verifyEqual( ...
                physio4all.get_example("brainstemfmri"), ...
                physio4all.get_example("brainhack23"));
        end

        function testOhbmPlanKeepsThreeModelsTogether(testCase)
            allJobs = physio4all_run_ohbm_abstract(PlanOnly=true);
            brainstemJobs = physio4all_run_ohbm_abstract( ...
                PlanOnly=true, Examples="brainstemfmri");
            fastJobs = physio4all_run_ohbm_abstract( ...
                PlanOnly=true, Examples="fastfmri");
            testCase.verifyEqual(height(allJobs), 6);
            testCase.verifyEqual(brainstemJobs, allJobs(1:3,:));
            testCase.verifyEqual(fastJobs, allJobs(4:6,:));
            testCase.verifyEqual(brainstemJobs.Model, ...
                ["model-001"; "model-002"; "model-007"]);
            testCase.verifyEqual(brainstemJobs.Assess, ...
                ["assess-002"; "assess-001"; "assess-001"]);
        end

        function testTsnrPairsFollowAvailablePhysiology(testCase)
            recording = physio4all.tsnr_comparison_pairs("recordings");
            tissue = physio4all.tsnr_comparison_pairs("acompcor");
            combined = physio4all.tsnr_comparison_pairs("recordings+acompcor");
            testCase.verifyEqual(recording.Numerator, "MotionRecordings");
            testCase.verifyEqual(recording.Denominator, "Motion");
            testCase.verifyEqual(tissue.Numerator, "MotionACompCor");
            testCase.verifyEqual(tissue.Denominator, "Motion");
            testCase.verifyEqual(combined.Numerator, ...
                ["MotionRecordings";"MotionACompCor";"Full";"Full";"Full"]);
            testCase.verifyEqual(combined.Denominator, ...
                ["Motion";"Motion";"Motion";"MotionRecordings";"MotionACompCor"]);
        end

        function testAssessmentConfigSeparatesFReportsFromTsnrPairs(testCase)
            dataset = physio4all.get_example("fastfmri");
            model = physio4all.get_model(dataset,"model-007");
            configured = physio4all.configure_model(dataset,model, ...
                "preproc-001","glm-001","assess-003");
            testCase.verifyEqual(configured.assessment.tsnrContrastNames, ...
                ["Recordings","Noise Rois"]);
            testCase.verifyEqual(height(configured.assessment.tsnrComparisons),5);
            testCase.verifyEqual(configured.physio.method,"recordings+acompcor");
        end

        function testBatchBuildersReturnExpectedModules(testCase)
            fixture = testCase.createDatasetFixture();
            example = fixture.Example;
            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);
            preprocessing = struct( ...
                motionFile=fullfile(fixture.Root, "rp_bold.txt"), ...
                glmBoldFile=runInfo.boldFile);
            physioOutputs = struct( ...
                regressorsFile=fullfile(fixture.Root, ...
                "multiple_regressors.txt"));

            preprocessingBatch = physio4all.build_preprocess_batch( ...
                runInfo, runInfo.boldFile, example);
            physioBatch = physio4all.build_physio_batch( ...
                runInfo, preprocessing, example, fixture.Root);
            glmBatch = physio4all.build_glm_batch( ...
                runInfo, preprocessing, physioOutputs, example, fixture.Root);

            testCase.verifyTrue(isfield(preprocessingBatch{1}.spm.spatial, ...
                "realign"));
            testCase.verifyTrue(iscellstr( ...
                preprocessingBatch{1}.spm.spatial.realign.estwrite.data{1}));
            testCase.verifyClass( ...
                preprocessingBatch{1}.spm.spatial.realign.estwrite. ...
                roptions.prefix, "char");
            testCase.verifyEqual( ...
                preprocessingBatch{1}.spm.spatial.realign.estwrite. ...
                eoptions.weight, {''});
            testCase.verifyTrue(isfield(physioBatch{1}.spm.tools, "physio"));
            testCase.verifyTrue(isfield(glmBatch{1}.spm.stats, "fmri_spec"));
            testCase.verifyTrue(iscellstr( ...
                glmBatch{1}.spm.stats.fmri_spec.sess.scans));
            testCase.verifyEqual( ...
                glmBatch{1}.spm.stats.fmri_spec.timing.fmri_t, 4);
            testCase.verifyEqual( ...
                glmBatch{1}.spm.stats.fmri_spec.timing.fmri_t0, 2);
            testCase.verifyEqual( ...
                physioBatch{1}.spm.tools.physio.scan_timing.sqpar.Nslices, 28);
            testCase.verifyEqual( ...
                physioBatch{1}.spm.tools.physio.scan_timing.sqpar.onset_slice, 14);
        end

        function testPreprocessingPromotesAndReusesCheckpoint(testCase)
            fixture = testCase.createDatasetFixture();
            example = fixture.Example;
            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);
            workFolder = fullfile(fixture.Root, "work");
            derivativeFolder = fullfile(fixture.Root, "derivatives", "preproc");
            testCase.createCompletedRealignment( ...
                runInfo, workFolder);

            firstOutputs = physio4all.preprocess( ...
                runInfo, example, workFolder, derivativeFolder, ...
                SmoothingFwhm=[0 0 0]);
            rmdir(workFolder, "s");
            reusedOutputs = physio4all.preprocess( ...
                runInfo, example, workFolder, derivativeFolder, ...
                SmoothingFwhm=[0 0 0]);
            checkpoint = jsondecode(fileread(firstOutputs.checkpointFile));
            [~, checkpointName, checkpointExtension] = ...
                fileparts(firstOutputs.checkpointFile);

            testCase.verifyTrue(isfile(firstOutputs.realignedBoldFile));
            testCase.verifyTrue(isfile(firstOutputs.motionFile));
            testCase.verifyTrue(isfile(firstOutputs.meanBoldFile));
            testCase.verifyTrue(isfile(firstOutputs.checkpointFile));
            testCase.verifyEqual(checkpointName, "preprocessing_checkpoint");
            testCase.verifyEqual(checkpointExtension, ".json");
            testCase.verifyEqual(string(checkpoint.stage), "preprocess");
            testCase.verifyEqual(checkpoint.smoothingFwhm(:)', [0 0 0]);
            testCase.verifyEqual(checkpoint.runInfo.nVolumes, 3);
            testCase.verifyTrue(startsWith(checkpoint.signature.bold.path, "sub-46/func/"));
            testCase.verifyEqual( ...
                reusedOutputs.glmBoldFile, firstOutputs.glmBoldFile);
            testCase.verifyFalse(firstOutputs.reused);
            testCase.verifyTrue(reusedOutputs.reused);

            % A partial cache must still reject a different smoothing kernel.
            delete(firstOutputs.motionFile);
            testCase.verifyError(@() physio4all.preprocess( ...
                runInfo, example, workFolder, derivativeFolder, ...
                SmoothingFwhm=[3 3 3]), 'physio4all:PreprocessingCacheMismatch');
        end

        function testInvalidStageIsRejected(testCase)
            testCase.verifyError(@() physio4all_run( ...
                "brainhack23", Stages="invalid"), ...
                "physio4all:InvalidStage");
        end

        function testModelConfigurationLoadsByID(testCase)
            example = physio4all.get_example("brainhack23");

            model = physio4all.get_model(example, "model-001");

            testCase.verifyEqual(model.id, "model-001");
            configured = physio4all.configure_model(example, model);
            testCase.verifyEqual(configured.preprocessing.smoothingFwhm, [3 3 3]);
            testCase.verifyEqual(configured.glm.highPassFilter, 128);
            testCase.verifyEqual(configured.assessment.tsnrContrastNames, model.defaultContrasts);
        end

        function testCombinedModelRetainsBothInputs(testCase)
            fixture = testCase.createDatasetFixture();
            example = physio4all.configure_model(fixture.Example, ...
                physio4all.get_model(fixture.Example, "model-007"));
            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);
            preprocessing = struct( ...
                motionFile=fullfile(fixture.Root, "rp_bold.txt"), ...
                realignedBoldFile=runInfo.boldFile, ...
                noiseRoiFiles=["wm.nii"; "csf.nii"]);

            batch = physio4all.build_physio_batch( ...
                runInfo, preprocessing, example, fixture.Root);
            physio = batch{1}.spm.tools.physio;

            testCase.verifyEqual(physio.log_files.cardiac, cellstr(runInfo.cardiacFile));
            testCase.verifyEqual(physio.log_files.respiration, cellstr(runInfo.respirationFile));
            testCase.verifyTrue(isfield(physio.scan_timing.sync, 'scan_timing_log'));
            testCase.verifyTrue(isfield(physio.model.retroicor, 'yes'));
            testCase.verifyTrue(isfield(physio.model.hrv, 'yes'));
            testCase.verifyTrue(isfield(physio.model.rvt, 'yes'));
            testCase.verifyEqual(physio.model.noise_rois.yes.n_components, [4 4]);
            testCase.verifyEqual(physio.model.noise_rois.yes.fmri_files, ...
                cellstr(runInfo.boldFile));
            testCase.verifyEqual(physio.model.movement.yes.order, 6);
            testCase.verifyEqual(example.assessment.tsnrContrastNames, ...
                ["Recordings", "Noise Rois"]);
        end

        function testCombinedModelRequiresRecordings(testCase)
            fixture = testCase.createDatasetFixture();
            example = physio4all.configure_model(fixture.Example, ...
                physio4all.get_model(fixture.Example, "model-007"));
            delete(fullfile(fixture.DataRoot, "openneuro", "ds004808", ...
                "sub-46", "physio", "Physio_fixture_sess1_PULS.log"));

            testCase.verifyError(@() physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot), ...
                'physio4all:FileSelection');
        end

        function testAcompcorStillWorksWithoutRecordings(testCase)
            fixture = testCase.createDatasetFixture();
            example = physio4all.configure_model(fixture.Example, ...
                physio4all.get_model(fixture.Example, "model-002"));
            rmdir(fullfile(fixture.DataRoot, "openneuro", "ds004808", ...
                "sub-46", "physio"), 's');
            runInfo = physio4all.resolve_files( ...
                example, "sub-46", 1, fixture.DataRoot);
            preprocessing = struct( ...
                motionFile=fullfile(fixture.Root, "rp_bold.txt"), ...
                realignedBoldFile=runInfo.boldFile, ...
                noiseRoiFiles=["wm.nii"; "csf.nii"]);

            batch = physio4all.build_physio_batch( ...
                runInfo, preprocessing, example, fixture.Root);
            physio = batch{1}.spm.tools.physio;

            testCase.verifyEqual(physio.log_files.cardiac, {''});
            testCase.verifyTrue(isfield(physio.scan_timing.sync, 'nominal'));
            testCase.verifyTrue(isfield(physio.model.retroicor, 'no'));
            testCase.verifyTrue(isfield(physio.model.noise_rois, 'yes'));
        end

        function testInvalidModelIDIsRejected(testCase)
            example = physio4all.get_example("brainhack23");

            testCase.verifyError( ...
                @() physio4all.get_model(example, "smooth-3mm"), ...
                "physio4all:InvalidConfigID");
        end

        function testLogFileIsModelSpecific(testCase)
            derivativesRunFolder = fullfile( ...
                "derivatives", "example-001", "sub-01", "run-02");

            logFile = physio4all.get_log_file( ...
                derivativesRunFolder, "sub-01", 2, "model-003");

            expected = fullfile(derivativesRunFolder, "logs", ...
                "model-003", ...
                "sub-01_run-02_model-003_pipeline.log");
            testCase.verifyEqual(logFile, expected);
        end

        function testAutomaticDiaryInitializesBeforeDataResolution(testCase)
            fixtureRoot = string(tempname);
            mkdir(fixtureRoot);
            testCase.addTeardown(@() rmdir(fixtureRoot, "s"));

            testCase.verifyError(@() physio4all_run( ...
                "brainhack23", ...
                DataRoot=fullfile(fixtureRoot, "missing-data"), ...
                DerivativesRoot=fullfile(fixtureRoot, "derivatives"), ...
                EnableDiary=true, Verbose=false), ...
                "physio4all:MissingFile");
        end
    end

    methods (Access = private)
        function [batch,run] = createWindowBatch(testCase)
            fixture = testCase.createDatasetFixture();
            example = physio4all.configure_model(fixture.Example, ...
                physio4all.get_model(fixture.Example,"model-007"));
            run = physio4all.resolve_files(example,"sub-46",1,fixture.DataRoot);
            preprocessing = struct('motionFile',"rp.nii.txt", ...
                'realignedBoldFile',run.boldFile,'noiseRoiFiles',["wm.nii";"csf.nii"]);
            fullBatch = physio4all.build_physio_batch(run,preprocessing,example,fixture.Root);
            batch = fullBatch{1}.spm.tools.physio;
            run = physio4all.select_volume_window(run,1);
        end

        function fixture = createDatasetFixture(testCase)
            example = physio4all.get_example("brainhack23");
            fixture.Example = physio4all.configure_model(example, physio4all.get_model(example));
            fixture.Root = string(tempname);
            fixture.DataRoot = fullfile(fixture.Root, "data");
            subjectRoot = fullfile(fixture.DataRoot, ...
                "openneuro", "ds004808", "sub-46");
            funcFolder = fullfile(subjectRoot, "func");
            physioFolder = fullfile(subjectRoot, "physio");
            mkdir(funcFolder);
            mkdir(physioFolder);
            testCase.addTeardown(@() rmdir(fixture.Root, "s"));

            boldBase = "sub-46_task-NAconf_run-01_bold";
            niftiwrite(zeros(2, 2, 4, 3, "single"), ...
                fullfile(funcFolder, boldBase + ".nii"));
            metadata = struct( ...
                RepetitionTime=1.25, ...
                SliceTiming=[0 0.5 0 0.5], ...
                MultibandAccelerationFactor=2, ...
                TaskName="NAconf");
            writelines(jsonencode(metadata), ...
                fullfile(funcFolder, boldBase + ".json"));
            writelines("test", fullfile(physioFolder, ...
                "Physio_fixture_sess1_PULS.log"));
            writelines("test", fullfile(physioFolder, ...
                "Physio_fixture_sess1_RESP.log"));
            writelines("test", fullfile(physioFolder, ...
                "Physio_fixture_sess1_Info.log"));
        end

        function createCompletedRealignment(~, runInfo, workFolder)
            mkdir(workFolder);
            [~, boldName, boldExtension] = fileparts(runInfo.boldFile);
            workingBoldFile = fullfile( ...
                workFolder, boldName + boldExtension);
            realignedBoldFile = fullfile( ...
                workFolder, "r" + boldName + boldExtension);
            meanBoldFile = fullfile( ...
                workFolder, "mean" + boldName + boldExtension);
            workingJsonFile = fullfile(workFolder, boldName + ".json");
            motionFile = fullfile(workFolder, "rp_" + boldName + ".txt");

            copyfile(runInfo.boldFile, workingBoldFile);
            copyfile(runInfo.boldFile, realignedBoldFile);
            copyfile(runInfo.boldFile, meanBoldFile);
            copyfile(runInfo.boldJsonFile, workingJsonFile);
            writematrix(zeros(runInfo.nVolumes, 6), motionFile);
        end
    end
end
