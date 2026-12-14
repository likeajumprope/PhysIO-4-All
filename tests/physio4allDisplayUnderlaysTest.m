classdef physio4allDisplayUnderlaysTest < matlab.unittest.TestCase
    %PHYSIO4ALLDISPLAYUNDERLAYSTEST Registration and resume regressions.
    methods (TestClassSetup)
        function addPaths(testCase)
            root = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root,'src')));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root,'external','spm')));
        end
    end

    methods (Test)
        function t1AndEpiLandmarksShareDisplayCoordinates(testCase)
            f = testCase.makeFixture();
            result = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            t1 = nifti(char(result.displayT1));
            epi = nifti(char(result.displayMean));
            % These corresponding native voxels both represent BOLD [3,6,8].
            % Noncommuting rotations catch missing, reversed or repeated transforms.
            expected = [13;-3;4;1];
            testCase.verifyEqual(t1.mat*[2;3;4;1], expected, AbsTol=1e-5);
            testCase.verifyEqual(t1.mat0*[2;3;4;1], expected, AbsTol=1e-5);
            testCase.verifyEqual(epi.mat*[2;3;2;1], expected, AbsTol=1e-5);
            testCase.verifyEqual(epi.mat0*[2;3;2;1], expected, AbsTol=1e-5);
            testCase.verifyEqual(spm_read_vols(spm_vol(char(result.displayT1))), f.T1Data);
            testCase.verifyEqual(spm_read_vols(spm_vol(char(result.displayMean))), f.MeanData);
            testCase.verifyEqual(spm_get_space(char(f.Anatomy.biasCorrectedFile)), f.T1Affine);
            testCase.verifyEqual(spm_get_space(char(f.Preprocessing.meanBoldFile)), f.MeanAffine);
        end

        function missingT1IsRestoredWithoutRewritingMean(testCase)
            f = testCase.makeFixture();
            first = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            meanBefore = physio4all.input_signature(first.displayMean);
            delete(first.displayT1);
            resumed = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            testCase.verifyEqual(resumed.displayT1, first.displayT1);
            testCase.verifyTrue(isfile(resumed.displayT1));
            testCase.verifyEqual(physio4all.input_signature(resumed.displayMean), meanBefore);
        end

        function changedRegistrationGetsANewDisplayCopy(testCase)
            f = testCase.makeFixture();
            first = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            f.Anatomy.sourceToBold(1,4) = f.Anatomy.sourceToBold(1,4) + 2;
            changed = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            testCase.verifyNotEqual(changed.displayT1, first.displayT1);
            testCase.verifyEqual(changed.displayMean, first.displayMean);
            testCase.verifyTrue(isfile(first.displayT1));
            testCase.verifyEqual(spm_get_space(char(changed.displayT1))*[2;3;4;1], ...
                [15;-3;4;1], AbsTol=1e-5);
        end

        function forcedRefreshStartsFromNativeSource(testCase)
            f = testCase.makeFixture();
            first = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            refreshed = physio4all.export_display_underlays(first, f.Preprocessing, true);
            testCase.verifyEqual(refreshed.displayT1, first.displayT1);
            testCase.verifyEqual(spm_get_space(char(refreshed.displayT1))*[2;3;4;1], ...
                [13;-3;4;1], AbsTol=1e-5);
            testCase.verifyEqual(spm_read_vols(spm_vol(char(refreshed.displayT1))), f.T1Data);
        end

        function meanEpiFallbackDoesNotRequireAStructural(testCase)
            f = testCase.makeFixture();
            f.Anatomy.sourceType = "meanBOLD";
            f.Anatomy = rmfield(f.Anatomy, {'biasCorrectedFile','sourceToBold'});
            result = physio4all.export_display_underlays(f.Anatomy, f.Preprocessing);
            testCase.verifyEqual(result.displayT1, "");
            testCase.verifyTrue(isfile(result.displayMean));
            testCase.verifyEqual(spm_get_space(char(result.displayMean))*[2;3;2;1], ...
                [13;-3;4;1], AbsTol=1e-5);
        end
    end

    methods (Access=private)
        function f = makeFixture(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f.Preprocessing.outputFolder = string(folder.Folder);
            f.Preprocessing.meanBoldFile = fullfile(folder.Folder, "mean.nii");
            f.Anatomy.biasCorrectedFile = fullfile(folder.Folder, "mT1w.nii");
            f.Anatomy.sourceType = "T1w";
            f.Anatomy.sourceToBold = [0 -1 0 2;1 0 0 -1;0 0 1 3;0 0 0 1];
            f.Anatomy.boldToDisplay = [1 0 0 10;0 0 -1 5;0 1 0 -2;0 0 0 1];
            f.T1Affine = [-1 0 0 9;0 1 0 -4;0 0 1 1;0 0 0 1];
            f.MeanAffine = [2 0 0 -1;0 2 0 0;0 0 2 4;0 0 0 1];
            f.T1Data = reshape(1:504, [7 8 9]);
            f.MeanData = reshape(1:120, [5 6 4]);
            t1 = struct('fname',char(f.Anatomy.biasCorrectedFile),'dim',[7 8 9], ...
                'mat',f.T1Affine,'dt',[16 0],'pinfo',[1;0;0]);
            epi = struct('fname',char(f.Preprocessing.meanBoldFile),'dim',[5 6 4], ...
                'mat',f.MeanAffine,'dt',[16 0],'pinfo',[1;0;0]);
            spm_write_vol(t1, f.T1Data);
            spm_write_vol(epi, f.MeanData);
        end
    end
end
