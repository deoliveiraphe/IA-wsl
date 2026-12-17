"""Extensao Omnigent 0.26: aba "Uso" (limites de uso Claude Code / Codex / agy)."""
from omnigent.extensions.api import (
    ExtensionEntrypoints,
    ExtensionManifest,
    ExtensionPermission,
    PageContribution,
    PrimaryNavigationContribution,
)

__version__ = "1.0.0"


def manifest() -> ExtensionManifest:
    return ExtensionManifest(
        id="ia-wsl.uso",
        display_name="Uso dos planos",
        distribution="ia-wsl-omnigent-uso",
        version=__version__,
        requires_omnigent="==0.26.0",
        extension_api=1,
        entrypoints=ExtensionEntrypoints(browser="dist/extension.js", browser_css="dist/extension.css"),
        permissions=frozenset({ExtensionPermission.NAVIGATION, ExtensionPermission.PROJECTS_READ}),
        pages=(PageContribution(id="ia-wsl.uso.page", title="Uso", route="uso", view="ia-wsl.uso.view"),),
        primary_navigation=(
            PrimaryNavigationContribution(id="ia-wsl.uso.nav", label="Uso", page="ia-wsl.uso.page", icon="dashboard", order=900),
        ),
    )
