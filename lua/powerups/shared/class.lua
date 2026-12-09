--[[
    Minimal class helper that reproduces the object model MoonScript's `class` keyword compiled to,
    so that the rewritten classes keep the exact same structure and lookup rules:

    - Classes are tables with `__init`, `__base`, `__name` and (when extending) `__parent`
    - Instances are created by calling the class, and use `__base` as their metatable
    - Instance lookups walk the `__base` chain (instance -> Class.__base -> Parent.__base -> ...)
      NOTE: Class statics (e.g. `Class.powerupID`) are NOT visible from instances, use `self.__class`
    - Class lookups check `__base` first, then fall back to the parent class (so statics are inherited)
    - `Parent.__inherited( Parent, Child )` is called once the child class is fully defined

    Usage:
        local MyClass, METHODS = Class.Create( "MyClass", ParentClass )

        MyClass.__init = function( self, ... ) ParentClass.__init( self, ... ) end
        function METHODS:DoThing() end

        MyClass.someStatic = true
        Class.Finalize( MyClass )
]]

local Class = {}

--- Creates a new class table and its method (base) table
--- @param name string The class name, stored in `__name`
--- @param parent table? The class to extend
--- @return table cls The class
--- @return table base The class's method table (`cls.__base`)
function Class.Create( name, parent )
    local base = {}
    base.__index = base

    local cls = {
        __base = base,
        __name = name,
    }

    local meta = {
        __call = function( c, ... )
            local instance = setmetatable( {}, base )
            c.__init( instance, ... )

            return instance
        end
    }

    if parent then
        setmetatable( base, parent.__base )

        cls.__parent = parent
        cls.__init = function( self, ... )
            return parent.__init( self, ... )
        end

        meta.__index = function( c, key )
            local val = rawget( base, key )
            if val ~= nil then return val end

            local parentClass = rawget( c, "__parent" )
            if parentClass then
                return parentClass[key]
            end
        end
    else
        cls.__init = function() end
        meta.__index = base
    end

    setmetatable( cls, meta )
    base.__class = cls

    return cls, base
end

--- Runs the parent's `__inherited` callback (if any). Call this after the class's statics have been set.
--- @param cls table The class created by Class.Create
function Class.Finalize( cls )
    local parent = rawget( cls, "__parent" )
    if not parent then return end

    if parent.__inherited then
        parent.__inherited( parent, cls )
    end
end

return Class
