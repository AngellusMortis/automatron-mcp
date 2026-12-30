"""Recipe lookup tools: find, machines and details."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    FindRecipesResult,
    RecipeDetailsResult,
    RecipeMachinesResult,
)


@register(scope=Scope.READ)
async def find_recipes(
    query: str | None = None,
    category: str | None = None,
    force: str | None = None,
    *,
    include_locked: bool = False,
    offset: int = 0,
    limit: int = 50,
) -> FindRecipesResult:
    """
    Find recipes by name, product or ingredient, optionally by category.

    Returns
    -------
    FindRecipesResult
        The matching recipes.

    """
    return await invoke("find_recipes", locals_to_params(locals()), FindRecipesResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def recipe_machines(
    recipe: str,
    force: str | None = None,
) -> RecipeMachinesResult:
    """
    List the machines that can run a recipe, slowest first.

    Returns
    -------
    RecipeMachinesResult
        The machines for the recipe.

    """
    return await invoke(
        "recipe_machines", locals_to_params(locals()), RecipeMachinesResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def recipe_details(
    recipe: str,
    force: str | None = None,
) -> RecipeDetailsResult:
    """
    Return one recipe's full data, with per-minute ingredient and product rates.

    Returns
    -------
    RecipeDetailsResult
        The recipe's details.

    """
    return await invoke(
        "recipe_details", locals_to_params(locals()), RecipeDetailsResult
    )  # type: ignore[return-value]
