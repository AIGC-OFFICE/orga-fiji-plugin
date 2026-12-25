// =============================================================================
// OrgaQC 2D Brightfield Batch Folder & Scattered Z-Stack Quantification Macro
// License: MIT (https://opensource.org/licenses/MIT)
// Repository: orga-fiji-plugin (Standalone Open-Source Local Synergy Tool)
//
// Supported Input Layouts:
//   1. Flat 2D Brightfield Folder:
//        input_dir/well_A01.tif, well_A02.tif, ...
//   2. Scattered Z-Stack Subfolders (e.g. Revvity Harmony / Keyence BZ-X800 exports):
//        input_dir/well_A01/well_A01_z01.tif ... well_A01_z05.tif
//        input_dir/well_A02/well_A02_z01.tif ... well_A02_z05.tif
//   3. Single Scattered Z-Stack Folder (auto-grouped by filename before _zNN / _ZNN):
//        input_dir/well_A01_z01.tif, well_A01_z02.tif, ...
//
// Zero-dependency native ImageJ / Fiji macro (no external format plugins).
// Research Use Only (RUO): Objective physical morphology parameters only.
// =============================================================================

var RUO_NOTICE = "Research Use Only (RUO): Objective physical morphology parameters only; not intended for medical or patient care decisions.";
var ROW_SPLIT_TOKEN = "\t<<ORGAQC_ROW_SPLIT>>\t";

macro "OrgaQC 2D Batch Folder" {
    inputDir = getDirectory("Choose Input Folder (2D Brightfield Images or Scattered Z-Stack Subfolders)");
    if (inputDir == "") {
        exit("Cancelled: no input folder selected.");
    }
    outputDir = getDirectory("Choose Output Folder for Batch CSV & QC Overlays");
    if (outputDir == "") {
        exit("Cancelled: no output folder selected.");
    }

    Dialog.create("OrgaQC 2D Batch Quantification Settings (MIT)");
    Dialog.addChoice("Folder structure mode:", newArray("Auto-Detect (2D or Scattered Z-Stack)", "Flat 2D Images Only", "Subfolders as Scattered Z-Stacks"), "Auto-Detect (2D or Scattered Z-Stack)");
    Dialog.addNumber("Fallback pixel size if uncalibrated (um/px):", 1.30, 4, 8, "um/px");
    Dialog.addCheckbox("Force fallback pixel size on all images", false);
    Dialog.addChoice("Auto-threshold method:", newArray("Otsu", "Triangle", "Default", "Huang", "Yen", "MinError"), "Otsu");
    Dialog.addNumber("Background rolling ball (px):", 60, 0, 6, "px");
    Dialog.addNumber("Gaussian blur sigma (px):", 1.5, 2, 6, "px");
    Dialog.addNumber("Min object area (um^2):", 500, 1, 8, "um^2");
    Dialog.addNumber("Max object area (um^2):", 2000000, 1, 10, "um^2");
    Dialog.addNumber("Min circularity (0-1):", 0.25, 2, 6, "");
    Dialog.addCheckbox("Apply watershed split for touching spheroids", true);
    Dialog.addCheckbox("Exclude objects touching image border", true);
    Dialog.addCheckbox("Save QC overlay PNGs", true);
    Dialog.show();

    layoutMode = Dialog.getChoice();
    fallbackUmPerPx = Dialog.getNumber();
    forceUmPerPx = Dialog.getCheckbox();
    thresholdMethod = Dialog.getChoice();
    rollingBall = Dialog.getNumber();
    blurSigma = Dialog.getNumber();
    minAreaUm2 = Dialog.getNumber();
    maxAreaUm2 = Dialog.getNumber();
    minCirc = Dialog.getNumber();
    useWatershed = Dialog.getCheckbox();
    excludeEdges = Dialog.getCheckbox();
    saveOverlays = Dialog.getCheckbox();

    if (fallbackUmPerPx <= 0) {
        exit("Invalid parameter: fallback pixel size (um/px) must be > 0.");
    }

    if (!File.exists(outputDir)) {
        File.makeDirectory(outputDir);
    }
    overlayDir = outputDir + "qc_overlays" + File.separator;
    if (saveOverlays && !File.exists(overlayDir)) {
        File.makeDirectory(overlayDir);
    }

    objHeader = "fov_id,selected_slice,object_id,area_um2,equivalent_diameter_um,estimated_volume_um3,major_axis_um,minor_axis_um,perimeter_um,feret_diameter_um,circularity,solidity,aspect_ratio,roundness,centroid_x_um,centroid_y_um,mean_intensity,mean_optical_density,um_per_pixel,ruo_notice\n";
    sumHeader = "fov_id,source_type,slice_count,selected_slice,focus_score,object_count,total_area_um2,mean_area_um2,mean_equivalent_diameter_um,total_estimated_volume_um3,mean_circularity,um_per_pixel,threshold_method,ruo_notice\n";

    allObjRows = objHeader;
    allSumRows = sumHeader;
    processedFovs = 0;

    setBatchMode(true);
    entries = getFileList(inputDir);
    Array.sort(entries);

    // Collect top-level subdirectories and top-level image files
    subDirs = newArray(0);
    topImages = newArray(0);
    for (i = 0; i < entries.length; i++) {
        entry = entries[i];
        if (endsWith(entry, "/") || endsWith(entry, File.separator)) {
            subDirs = Array.concat(subDirs, entry);
        } else if (isSupportedImage(entry)) {
            topImages = Array.concat(topImages, entry);
        }
    }

    // 1. Process subdirectories as scattered Z-stack FOVs (if applicable)
    if (layoutMode != "Flat 2D Images Only" && subDirs.length > 0) {
        for (d = 0; d < subDirs.length; d++) {
            subPath = inputDir + subDirs[d];
            fovName = replace(subDirs[d], "[/\\\\]+$", "");
            subFiles = getFileList(subPath);
            Array.sort(subFiles);
            slicePaths = newArray(0);
            for (k = 0; k < subFiles.length; k++) {
                if (!endsWith(subFiles[k], "/") && !endsWith(subFiles[k], File.separator) && isSupportedImage(subFiles[k])) {
                    slicePaths = Array.concat(slicePaths, subPath + subFiles[k]);
                }
            }
            if (slicePaths.length > 0) {
                res = processScatteredStack(fovName, slicePaths, fallbackUmPerPx, forceUmPerPx, thresholdMethod, rollingBall, blurSigma, minAreaUm2, maxAreaUm2, minCirc, useWatershed, excludeEdges, saveOverlays, overlayDir);
                sepIdx = indexOf(res, ROW_SPLIT_TOKEN);
                if (sepIdx >= 0) {
                    allSumRows = allSumRows + substring(res, 0, sepIdx);
                    allObjRows = allObjRows + substring(res, sepIdx + lengthOf(ROW_SPLIT_TOKEN));
                }
                processedFovs++;
            }
        }
    }

    // 2. Process top-level images (flat 2D OR grouped scattered Z-stack slices)
    if (topImages.length > 0) {
        if (layoutMode == "Auto-Detect (2D or Scattered Z-Stack)" && hasZSliceNaming(topImages)) {
            // Group top-level scattered Z-stack slices by prefix before _zNN / -zNN / _pNN
            groupKeys = newArray(0);
            for (i = 0; i < topImages.length; i++) {
                key = extractZGroupKey(topImages[i]);
                if (!arrayContains(groupKeys, key)) {
                    groupKeys = Array.concat(groupKeys, key);
                }
            }
            for (g = 0; g < groupKeys.length; g++) {
                gKey = groupKeys[g];
                gPaths = newArray(0);
                for (i = 0; i < topImages.length; i++) {
                    curKey = extractZGroupKey(topImages[i]);
                    if (curKey == gKey) {
                        gPaths = Array.concat(gPaths, inputDir + topImages[i]);
                    }
                }
                res = processScatteredStack(gKey, gPaths, fallbackUmPerPx, forceUmPerPx, thresholdMethod, rollingBall, blurSigma, minAreaUm2, maxAreaUm2, minCirc, useWatershed, excludeEdges, saveOverlays, overlayDir);
                sepIdx = indexOf(res, ROW_SPLIT_TOKEN);
                if (sepIdx >= 0) {
                    allSumRows = allSumRows + substring(res, 0, sepIdx);
                    allObjRows = allObjRows + substring(res, sepIdx + lengthOf(ROW_SPLIT_TOKEN));
                }
                processedFovs++;
            }
        } else {
            for (i = 0; i < topImages.length; i++) {
                imgPath = inputDir + topImages[i];
                fovName = stripExtension(topImages[i]);
                singleArr = newArray(imgPath);
                res = processScatteredStack(fovName, singleArr, fallbackUmPerPx, forceUmPerPx, thresholdMethod, rollingBall, blurSigma, minAreaUm2, maxAreaUm2, minCirc, useWatershed, excludeEdges, saveOverlays, overlayDir);
                sepIdx = indexOf(res, ROW_SPLIT_TOKEN);
                if (sepIdx >= 0) {
                    allSumRows = allSumRows + substring(res, 0, sepIdx);
                    allObjRows = allObjRows + substring(res, sepIdx + lengthOf(ROW_SPLIT_TOKEN));
                }
                processedFovs++;
            }
        }
    }

    setBatchMode(false);

    File.saveString(allObjRows, outputDir + "objects_metrics.csv");
    File.saveString(allSumRows, outputDir + "summary_fov_metrics.csv");

    print("============================================================");
    print("[OrgaQC 2D Batch] Processed " + processedFovs + " FOV(s).");
    print("  Object CSV : " + outputDir + "objects_metrics.csv");
    print("  Summary CSV: " + outputDir + "summary_fov_metrics.csv");
    if (saveOverlays) {
        print("  QC Overlays: " + overlayDir);
    }
    print("  Need 3D Matrigel Z-stack EDoF, 96/384-well plates, time-lapse tracking, or 4PL IC50?");
    print("  Try OrgaQC Vision AI: https://vision.orgaqc.com");
    print("  " + RUO_NOTICE);
    print("============================================================");
}

function processScatteredStack(fovName, slicePaths, fallbackUmPerPx, forceUmPerPx, thresholdMethod, rollingBall, blurSigma, minAreaUm2, maxAreaUm2, minCirc, useWatershed, excludeEdges, saveOverlays, overlayDir) {
    bestPath = slicePaths[0];
    bestScore = -1.0;
    bestSliceName = File.getName(slicePaths[0]);
    sliceCount = slicePaths.length;
    sourceType = "single_2d";
    if (sliceCount > 1) {
        sourceType = "scattered_zstack";
    }

    // Pick best-focus plane across scattered Z-stack files
    if (sliceCount > 1) {
        for (s = 0; s < sliceCount; s++) {
            open(slicePaths[s]);
            tmpId = getImageID();
            sc = computeSliceFocusScore(tmpId);
            selectImage(tmpId);
            close();
            if (sc > bestScore) {
                bestScore = sc;
                bestPath = slicePaths[s];
                bestSliceName = File.getName(slicePaths[s]);
            }
        }
    }

    // Open selected best-focus image (or multi-slice TIFF)
    open(bestPath);
    rawOpenId = getImageID();
    getDimensions(w, h, c, z, t);
    internalSlices = maxOf(z, t);

    if (internalSlices > 1) {
        sourceType = "tiff_zstack";
        sliceCount = internalSlices;
        bestIdx = 1;
        bestScore = -1.0;
        for (s = 1; s <= internalSlices; s++) {
            selectImage(rawOpenId);
            setSlice(s);
            sc = computeSliceFocusScore(rawOpenId);
            if (sc > bestScore) {
                bestScore = sc;
                bestIdx = s;
            }
        }
        selectImage(rawOpenId);
        setSlice(bestIdx);
        run("Duplicate...", "title=orga_work_raw");
        workId = getImageID();
        bestSliceName = File.getName(bestPath) + "#slice_" + IJ.pad(bestIdx, 3);
        selectImage(rawOpenId);
        close();
    } else {
        rename("orga_work_raw");
        workId = getImageID();
        if (bestScore < 0) {
            bestScore = computeSliceFocusScore(workId);
        }
    }

    // Resolve pixel calibration
    selectImage(workId);
    getPixelSize(unit, pw, ph);
    umPerPx = fallbackUmPerPx;
    if (!forceUmPerPx && pw > 0) {
        unitLower = toLowerCase(unit);
        microSign = fromCharCode(181) + "m";
        greekMu = fromCharCode(956) + "m";
        if (unitLower == "um" || unitLower == "micron" || unitLower == "microns" || unitLower == microSign || unitLower == greekMu) {
            umPerPx = pw;
        } else if (unitLower == "mm") {
            umPerPx = pw * 1000.0;
        } else if (unitLower == "nm") {
            umPerPx = pw / 1000.0;
        }
    }

    if (bitDepth() == 24) {
        run("8-bit");
    } else if (bitDepth() == 16 || bitDepth() == 32) {
        run("Enhance Contrast", "saturated=0.1");
        run("8-bit");
    }
    run("Set Scale...", "distance=1 known=" + umPerPx + " unit=um");
    bgIntensity = estimateBackgroundIntensity(workId);

    // Segment 2D brightfield spheroids/organoids
    selectImage(workId);
    run("Duplicate...", "title=orga_mask");
    maskId = getImageID();
    selectImage(maskId);
    if (rollingBall > 0) {
        run("Subtract Background...", "rolling=" + rollingBall + " light");
    }
    if (blurSigma > 0) {
        run("Gaussian Blur...", "sigma=" + blurSigma);
    }
    setOption("BlackBackground", true);
    setAutoThreshold(thresholdMethod);
    run("Convert to Mask");
    run("Fill Holes");
    run("Open");
    if (useWatershed) {
        run("Watershed");
    }

    run("Clear Results");
    roiManager("reset");
    run("Set Measurements...", "area mean standard min centroid perimeter bounding fit shape feret's integrated redirect=orga_work_raw decimal=4");
    paFlags = "size=" + minAreaUm2 + "-" + maxAreaUm2 + " circularity=" + minCirc + "-1.00 show=Nothing display clear add";
    if (excludeEdges) {
        paFlags = "size=" + minAreaUm2 + "-" + maxAreaUm2 + " circularity=" + minCirc + "-1.00 show=Nothing display exclude clear add";
    }
    selectImage(maskId);
    run("Analyze Particles...", paFlags);

    nObj = nResults;
    objRows = "";
    totalArea = 0.0;
    totalVol = 0.0;
    sumEqDiam = 0.0;
    sumCirc = 0.0;

    for (i = 0; i < nObj; i++) {
        areaUm2 = getResult("Area", i);
        eqDiamUm = 2.0 * sqrt(areaUm2 / PI);
        estVolUm3 = (PI / 6.0) * pow(eqDiamUm, 3);
        majorUm = getResult("Major", i);
        minorUm = getResult("Minor", i);
        perimUm = getResult("Perim.", i);
        feretUm = getResult("Feret", i);
        circ = getResult("Circ.", i);
        solidity = getResult("Solidity", i);
        ar = getResult("AR", i);
        roundVal = getResult("Round", i);
        cxUm = getResult("X", i);
        cyUm = getResult("Y", i);
        meanInt = getResult("Mean", i);
        safeInt = maxOf(meanInt, 1.0);
        meanOd = maxOf(0.0, -log(safeInt / bgIntensity) / log(10.0));

        totalArea += areaUm2;
        totalVol += estVolUm3;
        sumEqDiam += eqDiamUm;
        sumCirc += circ;

        objRows = objRows + csvEscape(fovName) + "," +
                   csvEscape(bestSliceName) + "," +
                   (i + 1) + "," +
                   d2s(areaUm2, 2) + "," +
                   d2s(eqDiamUm, 2) + "," +
                   d2s(estVolUm3, 1) + "," +
                   d2s(majorUm, 2) + "," +
                   d2s(minorUm, 2) + "," +
                   d2s(perimUm, 2) + "," +
                   d2s(feretUm, 2) + "," +
                   d2s(circ, 4) + "," +
                   d2s(solidity, 4) + "," +
                   d2s(ar, 4) + "," +
                   d2s(roundVal, 4) + "," +
                   d2s(cxUm, 2) + "," +
                   d2s(cyUm, 2) + "," +
                   d2s(meanInt, 2) + "," +
                   d2s(meanOd, 4) + "," +
                   d2s(umPerPx, 4) + "," +
                   csvEscape(RUO_NOTICE) + "\n";
    }

    meanArea = 0.0;
    meanEqDiam = 0.0;
    meanCirc = 0.0;
    if (nObj > 0) {
        meanArea = totalArea / nObj;
        meanEqDiam = sumEqDiam / nObj;
        meanCirc = sumCirc / nObj;
    }

    sumRow = "" + csvEscape(fovName) + "," +
             sourceType + "," +
             sliceCount + "," +
             csvEscape(bestSliceName) + "," +
             d2s(bestScore, 3) + "," +
             nObj + "," +
             d2s(totalArea, 2) + "," +
             d2s(meanArea, 2) + "," +
             d2s(meanEqDiam, 2) + "," +
             d2s(totalVol, 1) + "," +
             d2s(meanCirc, 4) + "," +
             d2s(umPerPx, 4) + "," +
             thresholdMethod + "," +
             csvEscape(RUO_NOTICE) + "\n";

    if (saveOverlays) {
        selectImage(workId);
        run("Duplicate...", "title=orga_qc");
        qcId = getImageID();
        selectImage(qcId);
        run("RGB Color");
        setForegroundColor(255, 107, 53);
        setLineWidth(2);
        setFont("SansSerif", 12, "bold");
        roiCount = roiManager("count");
        for (i = 0; i < roiCount; i++) {
            roiManager("select", i);
            run("Draw", "slice");
            if (i < nObj) {
                cxPx = round(getResult("X", i) / umPerPx);
                cyPx = round(getResult("Y", i) / umPerPx);
                drawString("" + (i + 1), cxPx - 4, cyPx + 4);
            }
        }
        run("Select None");
        saveAs("PNG", overlayDir + fovName + "_qc_overlay.png");
        close();
    }

    selectImage(maskId);
    close();
    selectImage(workId);
    close();

    return sumRow + ROW_SPLIT_TOKEN + objRows;
}

function computeSliceFocusScore(imgId) {
    selectImage(imgId);
    run("Duplicate...", "title=__orga_focus_tmp");
    tmpId = getImageID();
    selectImage(tmpId);
    if (bitDepth() == 24) {
        run("8-bit");
    }
    run("Find Edges");
    getRawStatistics(nPix, meanVal, minVal, maxVal, stdVal);
    close();
    return stdVal;
}

function estimateBackgroundIntensity(imgId) {
    selectImage(imgId);
    getHistogram(values, counts, 256);
    total = 0;
    for (k = 0; k < 256; k++) {
        total += counts[k];
    }
    target = total * 0.90;
    acc = 0;
    p90 = 220.0;
    for (k = 0; k < 256; k++) {
        acc += counts[k];
        if (acc >= target) {
            p90 = maxOf(values[k], 1.0);
            break;
        }
    }
    return p90;
}

function isSupportedImage(filename) {
    low = toLowerCase(filename);
    if (endsWith(low, "_qc_overlay.png")) {
        return false;
    }
    if (endsWith(low, ".tif") || endsWith(low, ".tiff") || endsWith(low, ".png") || endsWith(low, ".jpg") || endsWith(low, ".jpeg")) {
        return true;
    }
    return false;
}

function hasZSliceNaming(files) {
    zMatches = 0;
    for (i = 0; i < files.length; i++) {
        if (matches(toLowerCase(files[i]), ".*([_-]z[0-9]+|p[0-9]+_z[0-9]+)\\.(tif|tiff|png|jpg|jpeg)$")) {
            zMatches++;
        }
    }
    if (zMatches >= 2) {
        return true;
    }
    return false;
}

function extractZGroupKey(filename) {
    base = stripExtension(filename);
    return replace(base, "[_-][zZ][0-9]+$", "");
}

function arrayContains(arr, val) {
    for (i = 0; i < arr.length; i++) {
        if (arr[i] == val) {
            return true;
        }
    }
    return false;
}

function stripExtension(name) {
    dot = lastIndexOf(name, ".");
    if (dot > 0) {
        return substring(name, 0, dot);
    }
    return name;
}

function csvEscape(str) {
    cleaned = replace(str, "\"", "\"\"");
    return "\"" + cleaned + "\"";
}
