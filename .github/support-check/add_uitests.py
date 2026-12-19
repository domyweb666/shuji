"""暫時的：在雲端機器上把 UI 測試 target 加進 Shuji.xcodeproj，不進 repo 的專案檔。"""
import pathlib

P = pathlib.Path("Shuji.xcodeproj/project.pbxproj")
s = P.read_text(encoding="utf-8").replace("\r\n", "\n")
ID = "5B0000000000000000000{:03X}"
(PRODUCT, GROUP, TARGET, SRC, FW, RES, CFG, DBG, REL, DEP, PROXY) = (ID.format(i) for i in range(1, 12))
APP = "5A00000000000000000000B0"
PROJ = "5A00000000000000000000A0"


def after(marker, text):
    global s
    assert s.count(marker) == 1, marker
    s = s.replace(marker, marker + text)


def section(name, text):
    after(f"/* Begin {name} section */\n", text)


section("PBXContainerItemProxy", f"""\t\t{PROXY} = {{isa = PBXContainerItemProxy; containerPortal = {PROJ}; proxyType = 1; remoteGlobalIDString = {APP}; remoteInfo = Shuji; }};
""")
section("PBXFileReference", f"""\t\t{PRODUCT} = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = ShujiUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};
""")
section("PBXFileSystemSynchronizedRootGroup", f"""\t\t{GROUP} = {{isa = PBXFileSystemSynchronizedRootGroup; explicitFileTypes = {{}}; explicitFolders = (); path = ShujiUITests; sourceTree = "<group>"; }};
""")
for kind, pid in (("Sources", SRC), ("Frameworks", FW), ("Resources", RES)):
    section(f"PBX{kind}BuildPhase", f"""\t\t{pid} = {{isa = PBX{kind}BuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};
""")
section("PBXNativeTarget", f"""\t\t{TARGET} /* ShujiUITests */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {CFG};
\t\t\tbuildPhases = ({SRC}, {FW}, {RES}, );
\t\t\tbuildRules = ();
\t\t\tdependencies = ({DEP}, );
\t\t\tfileSystemSynchronizedGroups = ({GROUP}, );
\t\t\tname = ShujiUITests;
\t\t\tproductName = ShujiUITests;
\t\t\tproductReference = {PRODUCT};
\t\t\tproductType = "com.apple.product-type.bundle.ui-testing";
\t\t}};
""")
section("PBXTargetDependency", f"""\t\t{DEP} = {{isa = PBXTargetDependency; target = {APP}; targetProxy = {PROXY}; }};
""")
cfg = "".join(f"""\t\t{cid} = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = org.domyweb.shuji.uitests;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t\tTEST_TARGET_NAME = Shuji;
\t\t\t}};
\t\t\tname = {name};
\t\t}};
""" for cid, name in ((DBG, "Debug"), (REL, "Release")))
section("XCBuildConfiguration", cfg)
section("XCConfigurationList", f"""\t\t{CFG} = {{isa = XCConfigurationList; buildConfigurations = ({DBG}, {REL}, ); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};
""")
after("\t\t\t\t5A00000000000000000000A4 /* ShujiTests */,\n\t\t\t\t5A00000000000000000000A2 /* Products */,\n", f"\t\t\t\t{GROUP},\n")
after("\t\t\t\t5A00000000000000000000C1 /* ShujiTests.xctest */,\n", f"\t\t\t\t{PRODUCT},\n")
after("\t\t\ttargets = (\n", f"\t\t\t\t{TARGET} /* ShujiUITests */,\n")
after("\t\t\t\tTargetAttributes = {\n", f"\t\t\t\t\t{TARGET} = {{CreatedOnToolsVersion = 16.0; TestTargetID = {APP}; }};\n")
P.write_text(s, encoding="utf-8", newline="\n")


def ref(bid, product, name):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{bid}" '
            f'BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:Shuji.xcodeproj"/>')


app = ref(APP, "Shuji.app", "Shuji")
ui = ref(TARGET, "ShujiUITests.xctest", "ShujiUITests")
scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
    <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">{app}</BuildActionEntry>
  </BuildActionEntries></BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn" shouldUseLaunchSchemeArgsEnv="YES">
    <Testables><TestableReference skipped="NO" parallelizable="NO">{ui}</TestableReference></Testables>
  </TestAction>
  <LaunchAction buildConfiguration="Debug"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></LaunchAction>
</Scheme>
"""
pathlib.Path("Shuji.xcodeproj/xcshareddata/xcschemes/Shots.xcscheme").write_text(scheme, encoding="utf-8")
print("ok")
