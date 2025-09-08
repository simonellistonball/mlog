#!/usr/bin/env python3
"""
Script to add Widget Extension target to the mLog Xcode project
"""

import re
import uuid

def generate_xcode_id():
    """Generate a 24-character Xcode-style ID"""
    return ''.join([
        '20DBC',  # Prefix similar to existing IDs
        ''.join(f'{uuid.uuid4().hex[:2].upper()}' for _ in range(9))[:19]
    ])

def add_widget_target():
    project_path = '/workspace/ios-app/mLog.xcodeproj/project.pbxproj'
    
    # Read the project file
    with open(project_path, 'r') as f:
        content = f.read()
    
    # Generate unique IDs for the widget target
    widget_target_id = generate_xcode_id()
    widget_build_config_list_id = generate_xcode_id()
    widget_debug_config_id = generate_xcode_id()
    widget_release_config_id = generate_xcode_id()
    widget_info_plist_id = generate_xcode_id()
    widget_main_file_id = generate_xcode_id()
    
    # Widget files that need to be added to build phases
    widget_files = [
        ('20DBC4D52E44CBA200E6E916', 'WidgetConfiguration.swift'),
        ('20DBC4D72E44CBA200E6E916', 'SharedWidgetData.swift'),
        ('20DBC4D82E44CBA200E6E916', 'WidgetDataManager.swift'),
        ('20DBC4DC2E44CBA200E6E916', 'QuickLogIntent.swift'),
        ('20DBC4DE2E44CBA200E6E916', 'WidgetTimelineProvider.swift'),
        ('20DBC4E12E44CBA200E6E916', 'LargeWidget.swift'),
        ('20DBC4E22E44CBA200E6E916', 'MediumWidget.swift'),
        ('20DBC4E32E44CBA200E6E916', 'SmallWidget.swift'),
        ('20DBC4E42E44CBA200E6E916', 'WidgetPlaceholders.swift'),
        ('20DBC4E02E44CBA200E6E916', 'mLogWidgets.swift')
    ]
    
    # Add PBXBuildFile entries for widget files
    build_file_section = content[content.find('/* Begin PBXBuildFile section */'):content.find('/* End PBXBuildFile section */')]
    
    widget_build_files = []
    for file_id, filename in widget_files:
        build_file_id = generate_xcode_id()
        widget_build_files.append((build_file_id, file_id, filename))
    
    # Insert widget build file entries
    build_file_entries = []
    for build_file_id, file_id, filename in widget_build_files:
        build_file_entries.append(f"\t\t{build_file_id} /* {filename} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {filename} */; }};")
    
    # Find insertion point in PBXBuildFile section
    build_file_end = content.find('/* End PBXBuildFile section */')
    content = content[:build_file_end] + '\n'.join(build_file_entries) + '\n' + content[build_file_end:]
    
    # Add Widget Extension target
    widget_target = f'''
		{widget_target_id} /* mLogWidgets */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {widget_build_config_list_id} /* Build configuration list for PBXNativeTarget "mLogWidgets" */;
			buildPhases = (
				{generate_xcode_id()} /* Sources */,
				{generate_xcode_id()} /* Frameworks */,
				{generate_xcode_id()} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = mLogWidgets;
			productName = mLogWidgets;
			productReference = {generate_xcode_id()} /* mLogWidgets.appex */;
			productType = "com.apple.product-type.app-extension";
		}};'''
    
    # Insert widget target
    target_section_end = content.find('/* End PBXNativeTarget section */')
    content = content[:target_section_end] + widget_target + '\n' + content[target_section_end:]
    
    # Add build configuration for widget
    widget_configs = f'''
		{widget_build_config_list_id} /* Build configuration list for PBXNativeTarget "mLogWidgets" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{widget_debug_config_id} /* Debug */,
				{widget_release_config_id} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{widget_debug_config_id} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = mLogWidgets/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "mLog Widgets";
				INFOPLIST_KEY_NSHumanReadableCopyright = "";
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(inherited).widgets";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{widget_release_config_id} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = mLogWidgets/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "mLog Widgets";
				INFOPLIST_KEY_NSHumanReadableCopyright = "";
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(inherited).widgets";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};'''
    
    # Insert widget build configurations
    config_list_end = content.rfind('/* End XCConfigurationList section */')
    content = content[:config_list_end] + widget_configs + '\n' + content[config_list_end:]
    
    # Update project targets to include widget
    project_targets_pattern = r'(targets = \(\s*[^)]*)'
    project_targets_match = re.search(project_targets_pattern, content, re.MULTILINE | re.DOTALL)
    if project_targets_match:
        targets_section = project_targets_match.group(1)
        updated_targets = targets_section + f',\n\t\t\t\t{widget_target_id} /* mLogWidgets */'
        content = content.replace(targets_section, updated_targets)
    
    # Write back the modified project file
    with open(project_path, 'w') as f:
        f.write(content)
    
    print("✅ Widget Extension target added successfully!")
    print("🎯 Next steps:")
    print("1. Open mLog.xcodeproj in Xcode")
    print("2. Select the mLogWidgets scheme")
    print("3. Add App Groups capability to both targets")
    print("4. Configure bundle identifiers")

if __name__ == '__main__':
    add_widget_target()