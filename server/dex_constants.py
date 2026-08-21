"""
Roblox Dex Constants & Type Reflection Definitions
"""
from typing import Dict, List, Any, Optional

# Standard properties tracked per ClassName
CLASS_PROPERTIES: Dict[str, List[str]] = {
    "Instance": [
        "Name", "ClassName", "Parent", "Archivable"
    ],
    "BasePart": [
        "Position", "CFrame", "Size", "Orientation", "Rotation",
        "Anchored", "CanCollide", "CanTouch", "CanQuery", "CastShadow",
        "Color", "BrickColor", "Material", "Transparency", "Reflectance",
        "Mass", "AssemblyLinearVelocity", "AssemblyAngularVelocity", "Locked"
    ],
    "Part": [
        "Shape", "Position", "CFrame", "Size", "Orientation",
        "Anchored", "CanCollide", "Color", "Material", "Transparency"
    ],
    "MeshPart": [
        "MeshId", "TextureID", "Position", "CFrame", "Size",
        "Anchored", "CanCollide", "Color", "Material", "Transparency"
    ],
    "Model": [
        "PrimaryPart", "WorldPivot", "LevelOfDetail"
    ],
    "Humanoid": [
        "Health", "MaxHealth", "WalkSpeed", "JumpPower", "JumpHeight",
        "DisplayName", "RigType", "AutoRotate", "PlatformStand", "Sit",
        "FloorMaterial", "MoveDirection"
    ],
    "Player": [
        "UserId", "Name", "DisplayName", "AccountAge", "Team", "Neutral",
        "CharacterAppearanceId"
    ],
    "Camera": [
        "CFrame", "Focus", "FieldOfView", "CameraType", "CameraSubject",
        "ViewportSize", "NearPlaneZ"
    ],
    "PointLight": [
        "Brightness", "Color", "Enabled", "Range", "Shadows"
    ],
    "SpotLight": [
        "Angle", "Brightness", "Color", "Enabled", "Face", "Range", "Shadows"
    ],
    "SurfaceLight": [
        "Angle", "Brightness", "Color", "Enabled", "Face", "Range", "Shadows"
    ],
    "Sound": [
        "SoundId", "Volume", "PlaybackSpeed", "Playing", "Looped",
        "TimeLength", "TimePosition", "IsLoaded", "RollOffMode"
    ],
    "Highlight": [
        "FillColor", "FillTransparency", "OutlineColor", "OutlineTransparency",
        "Adornee", "Enabled", "DepthMode"
    ],
    "SelectionBox": [
        "Color3", "LineThickness", "Transparency", "Adornee", "Visible"
    ],
    "GuiObject": [
        "Position", "Size", "AnchorPoint", "BackgroundColor3",
        "BackgroundTransparency", "BorderColor3", "BorderSizePixel",
        "Visible", "ZIndex", "LayoutOrder"
    ],
    "TextLabel": [
        "Text", "TextColor3", "TextSize", "Font", "TextScaled",
        "TextWrapped", "TextTransparency", "TextStrokeColor3", "TextStrokeTransparency"
    ],
    "TextButton": [
        "Text", "TextColor3", "TextSize", "Font", "TextScaled",
        "AutoButtonColor", "Selected"
    ],
    "TextBox": [
        "Text", "TextColor3", "PlaceholderText", "ClearTextOnFocus", "MultiLine"
    ],
    "ImageLabel": [
        "Image", "ImageColor3", "ImageTransparency", "ScaleType"
    ],
    "ImageButton": [
        "Image", "ImageColor3", "ImageTransparency", "AutoButtonColor", "Selected"
    ],
    "Script": [
        "Enabled", "Disabled", "RunContext"
    ],
    "LocalScript": [
        "Enabled", "Disabled", "RunContext"
    ],
    "ModuleScript": [],
    "RemoteEvent": [],
    "RemoteFunction": [],
    "UnreliableRemoteEvent": [],
    "ProximityPrompt": [
        "ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance",
        "KeyboardKeyCode", "Enabled", "RequiresLineOfSight"
    ],
    "Attachment": [
        "Position", "CFrame", "Orientation", "Axis", "SecondaryAxis", "Visible"
    ],
    "Tool": [
        "ToolTip", "RequiresHandle", "CanBeDropped", "ManualActivationOnly", "Enabled"
    ]
}

# Key Roblox services commonly inspected
TOP_SERVICES = [
    "Workspace",
    "Players",
    "Lighting",
    "ReplicatedStorage",
    "ReplicatedFirst",
    "StarterGui",
    "StarterPack",
    "StarterPlayer",
    "SoundService",
    "Chat",
    "TextChatService",
    "CoreGui",
    "CorePackages"
]
